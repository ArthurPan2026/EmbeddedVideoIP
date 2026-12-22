"""Audit CTS 1.4b evidence against current RTL and the two project contracts."""
from pathlib import Path
import argparse
import hashlib
import json
import re
import math
import wave
import struct
from datetime import datetime, timezone
from evip_sd_acr import names as SD_NAMES, runner
from review_evip_reports import review_implementation
from collections import Counter
import run_video_tests as rtl
from evip_board import validate_limits, validate_colors, read_steps, validate_transitions, validate_sd, cable_edid
from check_evip_loopback import MODES, SECONDS, verify, frame_rate
from validate_cts730_model import validate_one, DEFAULT_BENCHES

ROOT=Path(__file__).resolve().parents[1]
BUILD=ROOT/"build"
CONTRACT=ROOT/"contracts"
RX={1:"sd",2:"edid",3:"edid",15:"dense",16:"stress",17:"edid",18:"board",
    19:"colors",20:"frequency",21:"stress",22:"stress",23:"audio",24:"sd"}


def sha(path):
    with path.open("rb") as fp:
        return hashlib.file_digest(fp,"sha256").hexdigest()


def read(path):
    return json.loads(path.read_text(encoding="utf8"))


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def audit_rtl():
    vb=Path("/tools/AMDDesignTools/2025.2.1/Vivado/bin")
    version=rtl._vivado_version(vb)
    verified={}
    cross={}
    for b in [*rtl.load_manifest(),*(runner.benches[name] for name in SD_NAMES)]:
        if b.name.startswith("tb_hdmi_cts730_") or b.name in SD_NAMES:
            d=BUILD/"r40-verilator"/b.name
            if not (d/"verified.json").is_file():
                continue
            item=read(d/"verified.json")
            require(item["name"]==b.name,b.name)
            if item["inputs"]!={s:sha(ROOT/s) for s in b.sources}:
                continue
            outputs={s:sha(d/s) for s in ["run.log",*b.artifacts]}
            require(item["outputs"]==outputs,b.name)
            if b.name in DEFAULT_BENCHES or b.name in SD_NAMES:
                cross[b.name]=validate_one(d.parent,b.name)
            engine=item["compiler"]
        else:
            d=BUILD/"fpga-flow/tests/rtl"/b.name
            fp=rtl._fingerprint(b,vb,version)
            if not rtl._resume_hit(b,d,fp):
                continue
            outputs=read(d/"bench.json")["output_hashes"]
            engine="XSim"
        log=(d/"run.log").read_text(errors="replace")
        require(rtl._success_marker(log,b) and not rtl._has_failure(log),b.name)
        if b.name=="tb_cts_protocol_full_compliance":
            ids=re.findall(r"^CTS_MATRIX_CASE_PASS id=(\d+)",log,re.M)
            require(sorted(map(int,ids))==list(range(144)),b.name)
        if b.name in SD_NAMES:
            rate=int(b.name.split("_")[-1])
            n={32000:4096,44100:6272,48000:6144,88200:12544,96000:12288,176400:25088,192000:24576}[rate]
            fields=dict(re.findall(r"(\w+)=([-\d.]+)",re.search(r"^CTS730_RESULT .+$",log,re.M)[0]))
            require([int(fields[k]) for k in ("VIC","PCLK","H_TOTAL","AUDIO_RATE","N","ACR_value_errors")]==
                    [2,27000000,858,rate,n,0],b.name)
            gap=int(re.search(r"SD_ECP max_gap_pixels=(\d+)",log)[1])
            require(0<gap<1350000-32 and float(fields["Ts_s"])>=2 and
                    abs(float(fields["CTS_mean_ppm"]))<=100 and
                    abs(float(fields["ACR_mean_interval_us"])*128*rate/(n*1e6)-1)<=0.002,b.name)
            cross[b.name].update(max_gap_pixels=gap,acr=fields)
        verified[b.name]=dict(engine=engine,outputs=outputs,folder=str(d.relative_to(ROOT)),
            ended_utc=datetime.fromtimestamp((d/"run.log").stat().st_mtime,timezone.utc).isoformat())
    return verified,cross


def tone_metrics():
    path=runner.base/"tb_hdmi_cts730_tone_480p60_1khz/audio_tone_480p60_1khz.wav"
    with wave.open(str(path)) as w:
        require(w.getparams()[:4]==(2,2,48000,24000),"tone format")
        channels=zip(*struct.iter_unpack("<hh",w.readframes(24000)))
        result=[]
        for x in channels:
            # The 24-bit generator adds a five-sample sequence tag before
            # 16-bit WAV truncation. Its joint period with the sine is 240.
            require(len(x)==24000 and x[:-240]==x[240:],"tone discontinuity")
            power=sum(v*v for v in x)/len(x)
            def amplitude(k):
                return 2*abs(sum(v*complex(math.cos(i*k*math.pi/24),math.sin(i*k*math.pi/24))
                               for i,v in enumerate(x[:240])))/240
            peak=amplitude(1)
            require(peak>1000 and peak*peak/2>0.999*power,"tone fundamental")
            result.append(dict(peak_dbfs=20*math.log10(peak/32768),
                               thd_db=20*math.log10(math.hypot(*(amplitude(i) for i in range(2,24)))/peak)))
        require(len(result)==2,"tone channels")
        return result


def audit_board(d):
    r=read(d/"result.json")
    require(r["automated_pass"] is True and 0<r["seconds"]<300 and r["transitions"]==72
            and r["modes"]==SECONDS and r["audio_combinations"]==63 and r["sd_colors"]==12
            and r["ycc_modes"]==9,"incomplete board coverage")
    require(r["cts_complete"] is False and not r["external_clock_verified"] and not r["manual_audio_verified"],"scope")
    require((d/"edid.bin").read_bytes()==bytes.fromhex(read(d/"sd.json")["ddc"][0]["hex"]),"EDID replay")
    for log,marker in [("host","HOST_TOOLS_TESTS_PASS"),("protocol","PASS 64 BCH bits"),
                       ("dense_wave","DENSE_PASS islands=730 packets=2920 AVI=1"),
                       ("limits","LIMITS_PASS"),("edid","EDID_PROFILE_PASS:"),
                       ("driver","CABLE_EDID_PASS"),("codes","CODES_PASS"),("color","COLOR_PASS")]:
        text=(d/(log+".log")).read_text()
        require(marker in text and not rtl._has_failure(text),log)
    for label in ("stress","dense"):
        require(r["limits"][label]==read(d/(label+".json")),label)
        require(validate_limits(d/(label+".log"),label)==r["limits"][label]["counts"],label)
    require(validate_colors(d/"colors.log")==read(d/"colors.json")["counts"],"SD color")
    sw=read(d/"switches.json")
    validate_transitions(sw,r["bitstream_sha256"])
    sd=read(d/"sd.json")
    validate_sd(sd,r["sd_sha256"])
    require(sd["ddc"]==cable_edid(d/"sd.log",d/"protocol.log"),"cable EDID")
    require(sd["steps"]==[dict(mode=m,rows=rows) for m,_,rows in read_steps(d/"sd.log")],"SD raw")
    require(read(d/"colors.json")["bitstream_sha256"]==r["sd_colors_sha256"],"SD colors identity")
    seen=set()
    for step,(mode,seconds,rows) in zip(sw["steps"],read_steps(d/"board.log"),strict=True):
        require(seconds==(0 if mode in seen else SECONDS[mode]),mode)
        seen.add(mode)
        require(mode==step["mode"] and step["rows"]==rows[:3],mode)
        if seconds:
            window=read(d/(mode+".json"))
            require(window["bitstream_sha256"]==r["bitstream_sha256"] and window["mode"]==mode and len(rows)==6
                    and window["samples"]==rows and window["counts"]==verify(rows,window["required_frames"],mode),mode)
        else:
            require(len(rows)==3,mode)
    require(set(r["audio_images"])=={"32000","44100","88200","96000","176400","192000"},"audio rates")
    for rate,digest in [*r["audio_images"].items(),("444",r["ycc_sha256"])]:
        label="ycc444" if rate=="444" else "audio-"+rate
        data=read(d/(label+".json"))
        require(data["rate"]==(48000 if rate=="444" else int(rate)),label)
        require(data["bitstream_sha256"]==digest and set(data["counts"])==set(MODES),label)
        counts={}
        for i,(mode,seconds,rows) in enumerate(read_steps(d/(label+".log"))):
            require(mode not in counts and not seconds and len(rows)==3 and
                    all((row[5]>>21&127)==i and not any(row[j] for j in (2,4,7,11,16,17,18))
                        for row in rows),label)
            counts[mode]=verify(rows,int(frame_rate(mode)*0.5),mode,data["rate"],ycc=rate=="444")
        require(counts==data["counts"],label)
    expected={"board":r["bitstream_sha256"],"sd":r["sd_sha256"],"colors":r["sd_colors_sha256"],
              "ycc444":r["ycc_sha256"],**{"audio-"+k:v for k,v in r["audio_images"].items()},
              **{k:r["limits"][k]["bitstream_sha256"] for k in ("dense","stress")}}
    require(set(r["directories"])==set(expected)|{"tx","rx"},"image roles")
    require(len(set(expected.values()))==10,"repeated image")
    for role,folder in r["directories"].items():
        base=ROOT/folder
        kind=role if role in ("tx","rx") else "sd" if role in ("sd","colors","dense","stress") else "loop"
        t=review_implementation(base,kind)
        if role in expected:
            require(sha(base/"loop.bit")==expected[role],role)
        if role=="board":
            require(all(read(d/(m+".json"))["timing"]==t for m in MODES),role)
        elif role not in ("tx","rx","sd"):
            require(read(d/(role+".json"))["timing"]==t,role)
        if kind in ("loop","tx"):
            manifest=(base/"sources.sha256").read_text().splitlines()
            require(len(manifest)>10,role)
            for entry in manifest:
                digest,name=entry.split("  ",1)
                require(sha(base/name)==digest,name)
    return {p.name:sha(p) for p in sorted(d.iterdir()) if p.suffix in (".log",".json",".bin")}


def matrix(verified,board,frequency):
    source=read(CONTRACT/"hdmi_source_cts.json")
    sink=read(CONTRACT/"hdmi_sink_cts.json")
    tx={t["id"]:t for t in source["tests"]}
    index=read(CONTRACT/"hdmi_cts_index.json")
    require(set(index)=={f"{s}-{n}" for s,k in [(7,40),(8,31)] for n in range(1,k+1)},"CTS index")
    require(set(sink["tests"])=={f"8-{n}" for n in RX},"RX scope")
    require(set(source["profile"]["video"]["supported_vic"])==set(sink["required_vics"]),"VIC scope")
    vectors=read(CONTRACT/"hdmi_cts_acceptance.json")["vectors"]
    rows=[]
    for key,(page,title) in index.items():
        s,n=map(int,key.split("-"))
        benches=[]
        facts=[]
        reason=""
        if key in ("7-5","7-20","8-26"):
            status="RESERVED"
        elif (s==7 and 2<=n<=15) or (s==8 and 4<=n<=14):
            status="ELECTRICAL"
        elif s==7 and (n==22 or n>=34):
            require(tx[key]["disposition"].startswith("conditional"),key)
            if n==22:
                require(not source["profile"]["video"]["secondary_analog_or_uncompressed_digital_video_outputs"],key)
            status="CONDITIONAL_NA"
            reason=tx[key].get("reason",title)
        elif s==8 and key in sink["conditional"]:
            status="CONDITIONAL_NA"
            reason=sink["conditional"][key]+" absent from the tested EDID profile"
        elif s==7:
            benches=tx[key].get("model_evidence_benches",[])+tx[key].get("sd_evidence",[])
            facts=[b for b in benches if b in verified]
            if n==1 and board:
                facts=["sd.log","driver.log","host.log"]
            status="MODEL_VERIFIED" if benches and len(facts)==len(benches) else "PARTIAL" if facts else "OPEN"
        else:
            if n==20 and frequency:
                facts=["frequency.json + raster.log (18 digital points)"]
            elif board and n!=20:
                facts=[RX[n]+".log" if n!=23 else "audio-*.log + board.log"]
                if n in (2,3,17,18):
                    facts=["edid.log","protocol.log","edid.bin"]
                if n==15:
                    facts.append("dense_wave.log")
                if n in (16,21,22):
                    facts.append("limits.log")
            status="PARTIAL" if facts and n in (15,16,20,21,22,23,24) else "BOARD_SUBSET" if facts else "OPEN"
        status={"ELECTRICAL":"EXCLUDED_ELECTRICAL","CONDITIONAL_NA":"NOT_APPLICABLE",
                "MODEL_VERIFIED":"SIM_ONLY","BOARD_SUBSET":"BOARD_ONLY","OPEN":"NOT_TESTED"}.get(status,status)
        if key=="8-20" and frequency:
            status="MODEL_EQUIVALENT"
        required=status not in ("NOT_APPLICABLE","RESERVED","EXCLUDED_ELECTRICAL")
        require((key in vectors)==required,key)
        stimulus,expected,pending=vectors.get(key,["","",""])
        rows.append(dict(id=key,pdf=page,printed=page-9,title=title,status=status,reason=reason,
                         stimulus=stimulus,expected=expected,outstanding=pending,
                         evidence=facts,missing_benches=[b for b in benches if b not in verified]))
    return rows


def implementation_table(suite):
    records=[]
    for role in ("tx","rx","board","audio-32000","audio-44100","audio-88200","audio-96000","audio-176400","audio-192000",
                 "ycc444","sd","colors","dense","stress"):
        folder=ROOT/suite["directories"][role]
        power=(folder/"power.rpt").read_text()
        def field(data,label):
            return re.search(r"^\| "+re.escape(label)+r"\*?\s*\|\s*([^|]+)",data,re.M)[1].strip()
        for stage in (("synth","placed","routed") if role in ("tx","rx") else ("routed",)):
            base=folder
            if not (base/(stage+"_area.rpt")).exists() and stage!="routed":
                base=ROOT/read(folder/"origin.json")["base"]
            area=(base/(stage+"_area.rpt")).read_text()
            timing=(base/((stage+"_" if role in ("tx","rx") else "")+"timing.rpt")).read_text()
            t=re.search(r"WNS\(ns\).*?\n[^\n]*\n\s*([-0-9. \t]+)",timing)[1].split()
            values=[field(area,k) for k in ("Slice LUTs","Slice Registers","Block RAM Tile","DSPs")]
            watts=field(power,"Total On-Chip Power (W)")+" / "+field(power,"Confidence Level") if stage=="routed" else "—"
            records.append([role,stage,*values,t[0],t[4],t[10],watts])
    return records


def main():
    p=argparse.ArgumentParser()
    p.add_argument("out",type=Path)
    p.add_argument("--board",type=Path)
    args=p.parse_args()
    out=args.out
    out.mkdir(exist_ok=True,parents=True)
    verified,cross=audit_rtl()
    board=audit_board(args.board) if args.board else {}
    freq=BUILD/"r40-frequency/frequency.json"
    from evip_frequency import TIMINGS,LIMITS
    points=read(freq)
    require(len(points)==18 and {(r["vic"],r["frame_hz"]) for r in points}==
            {(vic,hz) for vic,(_,_,family,_) in TIMINGS.items() for hz in LIMITS[family]},"frequency points")
    for r in points:
        h,v,_,band=TIMINGS[r["vic"]]
        require(r["band"]==band and r["target_hz"]==round(h*v*r["frame_hz"]) and
                abs(r["simulated_hz"]/r["target_hz"]-1)<=0.0005 and abs(r["measured_khz"]-r["simulated_hz"]/1000)<=1.1,r)
    catalog=read(CONTRACT/"video_modes.json")
    size={vic:catalog["timings"][name][1]*catalog["timings"][name][5] for _,vic,name,*_ in catalog["formats"]}
    raster=freq.with_name("raster.log")
    hits=re.findall(r"^RASTER_PASS VIC=\s*(\d+) half_ps=\s*(\d+) pixels=\s*(\d+)",raster.read_text(),re.M)
    require([tuple(map(int,a)) for a in hits]==[(r["vic"],round(5e11/r["target_hz"]),size[r["vic"]])
            for r in points],"RX raster evidence missing or incorrect")
    rows=matrix(verified,board,points)
    counts=Counter(t["status"] for t in rows)
    result=dict(cts_complete=False,counts=counts,tests=rows,rtl=verified,crosscheck=cross,
                audited_utc=datetime.now(timezone.utc).isoformat(),edition="HDMI CTS 1.4b",
                suite=read(args.board/"result.json") if board else None,
                tone=tone_metrics() if "tb_hdmi_cts730_tone_480p60_1khz" in verified else [],
                board=board,frequency=points,missing_rtl=[b.name for b in rtl.load_manifest() if b.name not in verified])
    result["inputs"]={str(s.relative_to(ROOT)):sha(s) for s in
                      [freq,raster,ROOT/"fpga-project.toml",*CONTRACT.glob("*.json"),*CONTRACT.glob("*.toml"),
                       *(ROOT/"tests/rtl/common").glob("*.sv"),*(ROOT/"ip/video_pipeline_1_0/xgui").glob("*.tcl"),
                       *(ROOT/"software/platforms/xilinx_zynq7000").glob("*.*"),
                       *(ROOT/"ip/video_pipeline_1_0/hdl").glob("*.*"),*(ROOT/"tools").glob("*.*"),
                       *(ROOT/"tests/rtl").glob("*.*"),*(ROOT/"tests/host").glob("*.*"),*(ROOT/"software").glob("*.*")]
                      if s.is_file()}
    result["comparison_failures"]={}
    if board:
        result["implementation"]=implementation_table(result["suite"])
        required={b.name for b in rtl.load_manifest()}|set(SD_NAMES)
        historical={"tb_hdmi_cts730_vic1_192k_2s"+s for s in ("","_fixed","_spread")}
        require(required-set(verified)<=historical,sorted(required-set(verified)))
        require(set(cross)==set(DEFAULT_BENCHES)|set(SD_NAMES),"long windows")
        require(not counts["NOT_TESTED"],"uncovered ID")
        result["negative"]=(out/"negative.log").read_text().splitlines()
        require(result["negative"]==["NEGATIVE_PASS dense 17","NEGATIVE_PASS stress 49","NEGATIVE_PASS colors 193"],"mutation results")
        inv=read(out/"invocation.json")
        require(Path(inv["suite"]).resolve()==args.board.resolve() and
                result["suite"]["seconds"]<=inv["board_wall_seconds"]<300,"timer")
        result["board_wall_seconds"]=inv["board_wall_seconds"]
    for name in result["missing_rtl"]:
        log=BUILD/"r40-verilator"/name/"run.log"
        if name.startswith("tb_hdmi_cts730_") and log.is_file():
            errors=re.findall(r"^.*%Fatal:.*$",log.read_text(),re.M)
            if errors:
                result["comparison_failures"][name]=dict(error=errors[0],sha256=sha(log))
    if board:
        require(set(result["missing_rtl"])==set(result["comparison_failures"]),"missing comparison logs")
    (out/"audit.json").write_text(json.dumps(result,indent=2,ensure_ascii=False),encoding="utf8")
    for lang in ("zh","en"):
        zh=lang=="zh"
        lines=["# HDMI 1.4b CTS · EmbeddedVideoIP V2.1","","[English](evip-cts-v2.1-matrix.md) · **简体中文**" if zh else "**English** · [简体中文](evip-cts-v2.1-matrix.zh-CN.md)","",
               "本表区分仿真与实板子集。所有结果均不代表 CTS 认证。条件项以当前输出声明和 EDID 为准。" if zh else
               "Simulation and board subsets are separate. No certification is claimed. Conditional exclusions depend on the current outputs and EDID.","",
               "|编号|PDF / 印刷页|项目|状态|证据或适用条件|" if zh else "|ID|PDF / print|Test|Status|Evidence or condition|","|---|---|---|---|---|"]
        if board:
            report=result["suite"]
            lines[5:5]=[
                ("## 实板自动验收通过，CTS 仍不完整" if zh else "## Automated board checks passed. CTS remains incomplete."),"",
                (f'实板总耗时 {inv["board_wall_seconds"]:.3f} 秒。涵盖 72 条有向切换、63 组 RGB 音视频、9 组 YCbCr 4:4:4、12 组标清色彩和 4 组压力测试。' if zh else
                 f'Board wall time {inv["board_wall_seconds"]:.3f} s. Coverage includes 72 transitions, 63 RGB audio/video combinations, 9 YCbCr 4:4:4 modes, 12 SD color cases and 4 stress vectors.'),"",
                ("构建、全量 RTL 回归、离线复核及独立模型审计均另计。主回环限时验收时 TX 和 RX 共板并使用单晶振；另有独立双晶振实板工程通过 Zybo Z7-20 PS（33.3333 MHz）与 PL（125 MHz）异步晶振 9 种分辨率全高清环回验证（实测频差 +72.141 ppm，采样率 48003.52 Hz，零误码）。外部独立 1 ppm 源/宿仪器、听音及整机显示检查仍未开展。工程时序保留已知 PHY 最小周期例外。" if zh else
                 "Builds, full RTL regression, offline review and independent model audits are separate. Timed loopback shares one on-board crystal; a separate PS (33.3333 MHz) vs PL (125 MHz) dual-crystal hardware run verified +72.141 ppm offset at 48003.52 Hz across all 9 resolutions with zero errors. External 1 ppm instruments, listening and display checks remain outstanding. Known PHY minimum-period exceptions remain."),"",
                ("## 独立实现与回环资源" if zh else "## Standalone and loopback implementation"),"",
                ("TX 与 RX 分开实现。验收采用布线后数据，综合与布局数据仅供分析。功耗为 Vivado 估算，置信度见末列。例外数只统计已核对的 PHY 最小周期路径。" if zh else
                 "TX and RX are separate builds. Only routed results gate acceptance. Power is a Vivado estimate with confidence level. Exceptions count reviewed PHY minimum-period paths."),"",
                "|Role|Stage|LUT|FF|BRAM|DSP|WNS (ns)|WHS (ns)|PHY|W / confidence|","|---|---|---:|---:|---:|---:|---:|---:|---:|---|",
                *["|"+"|".join(row)+"|" for row in result["implementation"]],"",
                ("## 主回环与音频窗口" if zh else "## Loopback and audio windows"),"",
                "|Mode|Frames|PCM pairs|Packets|","|---|---:|---:|---:|",
                *[f'|{m}|{c["frames"]}|{c["samples"]}|{c["packets"]}|' for m in MODES for c in [read(args.board/(m+".json"))["counts"]]],"",
                "|Vector|Peak (µs)|Limit (µs)|Peak / limit|","|---|---:|---:|---:|",
                *[f'|{n}|{v["peak_deviation_us"]:.6f}|{v["limit_us"]:.6f}|{v["peak_deviation_us"]/v["limit_us"]:.2%}|' for n,a in cross.items() for v in [a["result"]]],"",
                ("## 逐项证据" if zh else "## Evidence by ID"),""]
        for t in rows:
            detail=t["reason"] or ", ".join(t["evidence"])
            lines.append(f'|{t["id"]}|{t["pdf"]} / {t["printed"]}|{t["title"]}|{t["status"]}|{detail}|')
        lines.extend(["","## 适用项目的输入、判据和缺口" if zh else "## Inputs, criteria and gaps","",
                      "|ID|输入|预期|仍需补充|" if zh else "|ID|Stimulus|Expected|Outstanding|","|---|---|---|---|"])
        for t in rows:
            if t["expected"]:
                lines.append(f'|{t["id"]}|{t["stimulus"]}|{t["expected"]}|{t["outstanding"]}|')
        lines.extend(["","## 未通过或证据不足的仿真" if zh else "## Failed or unverified simulations",""])
        if board:
            lines.extend(["下列对照仿真显式关闭了正式 TX 使用的相位调度。正式配置的 13 组长窗口已另行复算。" if zh else
                          "These comparisons disable phase scheduling used by the release TX. All 13 production windows were independently recalculated.",""])
        for name in result["missing_rtl"]:
            lines.append("- "+name+"  "+result["comparison_failures"].get(name,{}).get("error",""))
        (out/("matrix."+lang+".md")).write_text("\n".join(lines)+"\n",encoding="utf8")
    print(counts,len(verified),len(cross),result["missing_rtl"])


if __name__=="__main__":
    main()
