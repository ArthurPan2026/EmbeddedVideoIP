"""Exercise every directed pair of loopback modes before the long windows."""
import hashlib
import json
from pathlib import Path
import subprocess
import math
import re
import time
import argparse
import sys
import tempfile
import shutil

from check_evip_loopback import MODES, SECONDS, frame_rate, verify, valid_acr

def transition_cycle():
    outgoing = {a: [b for b in MODES if a != b] for a in MODES}
    stack, path = ["1080p60"], []
    while stack:
        if outgoing[stack[-1]]:
            stack.append(outgoing[stack[-1]].pop())
        else:
            path.append(stack.pop())
    return tuple(reversed(path))


STEPS = transition_cycle()
SD_STEPS = ("480p60","clock_off","576p50","hpd_low","480p60",
            "hpd_low","576p50","clock_off","480p60")


def read_steps(log):
    for block in log.read_text().split("STEP ")[1:]:
        mode, seconds = block.splitlines()[0].split()
        rows = [[int(x,16) for x in line.split()] for line in block.splitlines()
                if line.startswith("210decaf ")]
        yield mode,int(seconds),rows


def cable_edid(path, protocol=None):
    blocks = path.read_text().split("STEP ")[1:]
    results = []
    for i, block in enumerate(blocks):
        mode = block.split()[0]
        scans = [bytes.fromhex(line[4:]) for line in block.splitlines() if line.startswith("DDC ")]
        if mode in ("clock_off","hpd_low"):
            if scans:
                raise ValueError("Unexpected DDC snapshot during loss of clock")
            continue
        if len(scans)!=2 or len(scans[0])!=260 or scans[0]!=scans[1]:
            raise ValueError(f"Missing or unstable DDC reading at step {i}")
        edid = scans[0][:256]
        flags = int.from_bytes(scans[0][256:],"little")
        count, period = flags>>16 & 255, flags&4095
        if flags>>24 != 0xdd or (flags>>12 & 15)!=1 or not 1000<=period<=1202:
            raise ValueError(f"DDC NACK, incomplete or clock out of bounds at {i}: {flags:08x}")
        if count!=1+sum(m=="hpd_low" for m in SD_STEPS[:i]):
            raise ValueError(f"Unexpected DDC transaction count {count} at {i}")
        if edid[:8]!=bytes.fromhex("00ffffffffffff00") or edid[126]!=1 or edid[128:130]!=bytes([2,3]):
            raise ValueError("Bad EDID block structure")
        if sum(edid[:128])%256 or sum(edid[128:])%256:
            raise ValueError("Cable EDID checksum")
        if edid[131]&0x30 != 0x30:
            raise ValueError("Missing paired YCbCr capability bits")
        if results and results[0]["hex"]!=edid.hex():
            raise ValueError("EDID changed across HPD")
        results.append(dict(step=i, reads=count, min_scl_cycles=period, hex=edid.hex()))
    if [x["reads"] for x in results]!=[1,1,2,3,3]:
        raise ValueError("EDID recovery sequence")
    if protocol is not None:
        expected=re.findall(r"EDID_ROM\s+0\s+([0-9a-fA-F]{512})",protocol.read_text())
        if len(expected)!=1 or bytes.fromhex(expected[0])[::-1]!=edid:
            raise ValueError("Readback differs from actual AUDIO+YCC ROM")
    return results


def validate_sd(data,digest):
    if data["bitstream_sha256"]!=digest or tuple(s["mode"] for s in data["steps"])!=SD_STEPS:
        raise ValueError("SD sequence or image mismatch")
    for i,step in enumerate(data["steps"]):
        mode,rows = step["mode"],step["rows"]
        code = ("hpd_low","clock_off","576p50","480p60").index(mode)
        if len(rows)!=(3 if code<2 else 6):
            raise ValueError("SD snapshots missing")
        for row in rows:
            if len(row)!=20 or row[0]!=0x210decaf or row[5]>>24!=(code<<6|i):
                raise ValueError(f"Unexpected SD command {i} {row}")
            khz = row[6]&0x3ffff
            if code<2:
                # The pixel clock is stopped. Only the independent clock
                # monitor, link flags and output counters are live.
                if khz or row[5]&0x13!=code or row[1]!=rows[0][1]:
                    raise ValueError(f"Clock/HPD injection failed {i} {row}")
                continue
            ht,vt,h = (864,625,576) if code==2 else (858,525,480)
            if abs(khz-27000)>10 or row[5]&255!=0xfb or row[8:10]!=[h<<16|720,vt<<16|ht]:
                raise ValueError(f"SD timing or lock {i} {row}")
            if row[19]&7!=4 or any(row[j] for j in (2,3,4,7,11,12,13,14,15,16,17,18)):
                raise ValueError(f"DVI data, audio, packet or video error {i} {row}")
        if code>=2:
            delta=rows[-1][1]-rows[0][1]
            if not (4*27000000/(ht*vt) <= delta <= 6*27000000/(ht*vt)):
                raise ValueError(f"DVI frame rate {i} {delta}")
            if abs(rows[-1][10]-rows[0][10]-delta)>1:
                raise ValueError("DVI lost frames")
            if any(a[5]!=b[5] or a[1]>=b[1] for a,b in zip(rows,rows[1:])):
                raise ValueError("DVI link interruption")


def validate_step(index, rows):
    mode = STEPS[index]
    code, hz, vic, width, height, ht, vt = MODES[mode]
    if len(rows) != 3:
        raise ValueError("Missing snapshots")
    for row in rows:
        if len(row)!=20 or row[0]!=0x210decaf:
            raise ValueError("Scan format")
        if row[5]>>21 != (code<<7 | index) or row[5]&255 != 0xfb:
            raise ValueError(f"Mode or lock failure at {mode} {row}")
        if any(row[i] for i in (2,4,7,11,16,17,18)):
            raise ValueError(f"Errors during switch to {mode} {row}")
        if abs((row[6]&0x3ffff)-hz/1000)>80 or row[8:10]!=[height<<16|width, vt<<16|ht]:
            raise ValueError(f"Wrong timing at {mode} {row}")
        if (row[12]>>12&3)!=(1 if vic in (1,2,17) else 2) or row[12]>>24!=vic or not valid_acr(row[13:15],hz,48000) or row[19]&7!=6:
            raise ValueError(f"Wrong AVI or audio at {mode} {row}")
    for a,b in zip(rows,rows[1:]):
        if a[5]!=b[5] or any(b[i]<=a[i] for i in (1,3,10,15)):
            raise ValueError(f"Unstable link at {mode}")


def validate_transitions(data, digest):
    if data["bitstream_sha256"] != digest:
        raise ValueError("Switch image mismatch")
    steps = data["steps"]
    modes = tuple(s["mode"] for s in steps)
    if modes != STEPS or set(zip(modes,modes[1:])) != {(a,b) for a in MODES for b in MODES if a!=b}:
        raise ValueError("Incomplete switch coverage")
    for i,step in enumerate(steps):
        validate_step(i,step["rows"])
        if i and MODES[modes[i]][1] == MODES[modes[i-1]][1]:
            if (step["rows"][0][5] ^ steps[i-1]["rows"][-1][5]) & 0x1fff00:
                raise ValueError("Loss of lock during same-clock transition")
        if i and any(step["rows"][0][j] <= steps[i-1]["rows"][-1][j] for j in (1,3)):
            raise ValueError("Frame or sample counter reset across switch")


COLOR_CODES = (3,2,1,0,7,6,5,4,11,10,9,8)


def validate_colors(raw):
    counts = {}
    for index,(code,step) in enumerate(zip(COLOR_CODES,read_steps(raw),strict=True)):
        mode,seconds,rows = step
        if mode!=f"sdcolor{code}" or seconds or len(rows)!=3:
            raise ValueError((mode,seconds,len(rows)))
        fmt,wide,ntsc = code>>2,code>>1&1,code&1
        ht,vt,h,vic = (858,525,480,2) if ntsc else (864,625,576,17)
        avi = (vic+wide)<<24 | (0x40 if fmt else 0)<<8 | (wide+1)<<12 | fmt<<5
        for row in rows:
            if len(row)!=20 or row[0]!=0x210decaf or row[5]>>21!=(code<<7|index):
                raise ValueError(("SD command",index,row))
            if row[5]&255!=0xfb or abs((row[6]&0x3ffff)-27000)>10 or row[8:10]!=[h<<16|720,vt<<16|ht]:
                raise ValueError(("SD link",code,row))
            if row[12]!=avi or row[19]!=6 or any(row[j] for j in (2,3,4,7,11,13,14,16,17,18)):
                raise ValueError(("SD AVI or data",code,hex(avi),row))
        for a,b in zip(rows,rows[1:]):
            if a[5]!=b[5] or any(b[j]<=a[j] for j in (1,10,15)):
                raise ValueError(("SD interruption",code))
        frames,inputs,packets = (rows[-1][j]-rows[0][j] for j in (1,10,15))
        # Compare integer pixel periods. 0.14*27e6/(864*625) rounds above 7.
        if not 140*27000<=frames*ht*vt<=350*27000 or max(abs(frames-inputs),abs(frames-packets))>1:
            raise ValueError(("SD continuity",code,frames,inputs,packets))
        counts[mode]=dict(vic=vic+wide,format=("RGB","422","444")[fmt],
                          outputs=frames,inputs=inputs,packets=packets)
    return counts


def measure_colors(directory,output,run):
    from review_evip_reports import review_implementation
    timing=review_implementation(directory,"sd")
    image=directory/"loop.bit"
    digest=hashlib.sha256(image.read_bytes()).hexdigest()
    cmd=["xsdb",str(Path(__file__).resolve().with_name("evip_scan.tcl")),"loop.bit","-suite"]
    for code in COLOR_CODES:
        cmd.extend([f"sdcolor{code}","0"])
    run("colors",cmd,directory)
    counts=validate_colors(output/"colors.log")
    if hashlib.sha256(image.read_bytes()).hexdigest()!=digest:
        raise ValueError("SD color image changed")
    result=dict(bitstream_sha256=digest,timing=timing,counts=counts)
    (output/"colors.json").write_text(json.dumps(result,indent=2))
    return result


def verify_codes(here,hdl,output,run):
    folder=output/"codes"
    folder.mkdir()
    run("codes_compile",["xvlog","-sv",hdl/"embedded_video_ip_reset_sync.sv",
        hdl/"hdmi_tmds_video_encoder.sv",hdl/"hdmi_terc4_encoder.sv",
        here/"evip_reference.sv",here/"tb_evip_codes.sv"],folder)
    run("codes_elab",["xelab","tb_evip_codes","-s","codes"],folder)
    run("codes",["xsim","codes","-runall"],folder)
    log=(output/"codes.log").read_text()
    if not re.search("^CODES_PASS matrix=8192 reference=19440$",log,re.M) or re.search("^(Fatal|ERROR):",log,re.M):
        raise ValueError("TMDS codes")


def validate_limits(raw,label):
    dense=label=="dense"
    expected=[("dense",3,0,0)] if dense else [("minN",3,4096,18000),("maxN",1,20480,90000),("jitter",0,6144,27000)]
    counts={}
    for i,((name,code,n,cts),(mode,seconds,rows)) in enumerate(zip(expected,read_steps(raw),strict=True)):
        if name!=mode or seconds or len(rows)!=3:
            raise ValueError(("Missing limit snapshots",mode))
        for r in rows:
            if len(r)!=20 or r[0]!=0x210decaf or r[5]>>24!=(code<<6|i) or r[5]&255!=0xfb:
                raise ValueError(("Lock or command",mode,r))
            if abs((r[6]&0x3ffff)-(25179 if dense else 27000))>10:
                raise ValueError(("Clock",mode,r))
            if r[8:10]!=[480<<16|(640 if dense else 720),525<<16|(800 if dense else 858)]:
                raise ValueError(("Raster",mode,r))
            if r[12:15]!=[0x01001000 if dense else 0x02001000,n,cts] or r[19]!=(6 if dense else 14):
                raise ValueError(("InfoFrames or ACR",mode,r))
            if any(r[k] for k in (2,4,7,11,16,17,18)) or (dense and r[3]):
                raise ValueError(("Data integrity",mode,r))
        for a,b in zip(rows,rows[1:]):
            if a[5]!=b[5] or any(a[k]>=b[k] for k in ((1,10,15) if dense else (1,3,10,15))):
                raise ValueError(("Interruption",mode))
        out,pcm,frames,packets=(rows[-1][k]-rows[0][k] for k in (1,3,10,15))
        per_frame=2920 if dense else 1057
        if not 8<=out<=24 or abs(out-frames)>1 or abs(frames*per_frame-packets)>per_frame:
            raise ValueError(("Frame or packet cadence",mode,out,frames,packets))
        if not dense and (abs(pcm-frames*800.8)>809 or abs(pcm-packets*800.8/1057)>18):
            raise ValueError(("Sample cadence",mode,pcm,packets))
        counts[mode]=dict(outputs=out,inputs=frames,packets=packets,pcm=pcm,n=n,cts=cts)
    return counts


def measure_limits(directory,output,run,label):
    from review_evip_reports import review_implementation
    timing=review_implementation(directory,"sd")
    image=directory/"loop.bit"
    digest=hashlib.sha256(image.read_bytes()).hexdigest()
    modes=["dense"] if label=="dense" else ["minN","maxN","jitter"]
    cmd=["xsdb",str(Path(__file__).resolve().with_name("evip_scan.tcl")),"loop.bit","-suite"]
    for mode in modes:
        cmd.extend([mode,"0"])
    run(label,cmd,directory)
    counts=validate_limits(output/(label+".log"),label)
    if hashlib.sha256(image.read_bytes()).hexdigest()!=digest:
        raise ValueError("Limit image changed")
    result=dict(bitstream_sha256=digest,timing=timing,counts=counts)
    (output/(label+".json")).write_text(json.dumps(result,indent=2))
    return result


def verify_limits(here,hdl,output,run):
    folder=output/"limits"
    folder.mkdir()
    run("limits_compile",["xvlog","-sv","-d","EVIP_STRESS",
        *(hdl/(f+".sv") for f in ("hdmi_bch_ecc","evip_rx_decode","hdmi_audio_sample_packet",
          "hdmi_terc4_encoder","hdmi_tmds_video_encoder","embedded_video_ip_reset_sync")),
        here/"evip_stimulus.sv",here/"evip_reference.sv",here/"tb_evip_limits.sv"],folder)
    run("limits_elab",["xelab","tb_evip_limits","-s","limits"],folder)
    run("limits",["xsim","limits","-runall"],folder)
    log=(output/"limits.log").read_text()
    if log.count("LIMIT_WINDOW")!=3 or not re.search("^LIMITS_PASS$",log,re.M) or re.search("^(Fatal|ERROR):",log,re.M):
        raise ValueError("Invalid stress waveform")
    run("dense_compile",["xvlog","-sv",here/"evip_reference.sv",here/"tb_evip_dense.sv"],folder)
    run("dense_elab",["xelab","tb_evip_dense","-s","dense"],folder)
    run("dense_wave",["xsim","dense","-runall"],folder)
    log=(output/"dense_wave.log").read_text()
    if not re.search("^DENSE_PASS islands=730 packets=2920 AVI=1$",log,re.M) or re.search("^(Fatal|ERROR):",log,re.M):
        raise ValueError("Invalid dense waveform")


def main():
    start = time.monotonic()
    here = Path(__file__).resolve().parent
    root = here.parent
    parser = argparse.ArgumentParser()
    for name in ("tx","rx","loop","sd","dense","stress"):
        parser.add_argument("--"+name, required=True, type=Path)
    parser.add_argument("--ycc", type=Path, required=True)
    parser.add_argument("--colors", type=Path, required=True)
    parser.add_argument("--audio-prefix", required=True)
    parser.add_argument("--audio-dir", action="append", default=[], type=Path)
    args = parser.parse_args()
    loop = args.loop.resolve()
    output = Path(tempfile.mkdtemp(dir=loop, prefix="suite-"))
    print(output,flush=True)
    def run(label,cmd,cwd=root):
        with (output/(label+".log")).open("w") as log:
            subprocess.run(cmd, cwd=cwd, stdout=log, stderr=subprocess.STDOUT,
                           check=True, timeout=295-(time.monotonic()-start))
        print(label, round(time.monotonic()-start,2), flush=True)
    sd=args.sd.resolve()
    sd_cmd=["xsdb",str(here/"evip_scan.tcl"),"loop.bit","-suite"]
    for mode in SD_STEPS:
        sd_cmd.extend([mode,"3" if mode[0].isdigit() else "0"])
    sd_digest=hashlib.sha256((sd/"loop.bit").read_bytes()).hexdigest()
    run("sd",sd_cmd,sd)
    sd_data=dict(bitstream_sha256=sd_digest,ddc=cable_edid(output/"sd.log"),steps=[
        dict(mode=mode,rows=rows) for mode,_,rows in read_steps(output/"sd.log")])
    (output/"sd.json").write_text(json.dumps(sd_data,indent=2))
    validate_sd(sd_data,sd_digest)
    def supplemental():
        run("host",[sys.executable,here/"run_host_tests.py"])
        capture = output/"edid.bin"
        capture.write_bytes(bytes.fromhex(sd_data["ddc"][0]["hex"]))
        replay = output/"driver_replay"
        run("driver_compile", ["gcc", "-std=c99", "-Wall", "-Wextra", "-Werror", "-pedantic",
                               root/"software/video_edid.c", root/"software/video_out.c",
                               root/"tests/host/test_video_out.c", "-o", replay])
        run("driver", [replay, capture])
        if (output/"driver.log").read_text().strip() != "CABLE_EDID_PASS modes=9 masks=256 rates=7 basic_rejections=4":
            raise ValueError("Missing EDID driver replay result")
        run("catalog",[sys.executable,here/"generate_video_modes.py"])
        # Only exercise data not supplied by the RGB physical source.
        hdl = root/"ip/video_pipeline_1_0/hdl"
        for test,top,extra,marker in (("protocol","tb_evip_rx","evip_rx_edid","PASS "),
                                      ("color","tb_evip_color","evip_rx_stream","COLOR_PASS")):
            folder = output/test
            folder.mkdir()
            run(test+"_compile",["xvlog","-sv",hdl/"evip_modes.sv",hdl/"hdmi_bch_ecc.sv",hdl/"evip_rx_decode.sv",
                                 hdl/(extra+".sv"),*([here/"tb_evip_edid_rom.sv"] if test=="protocol" else []),
                                 here/(top+".sv")],folder)
            opts = []
            if test=="color":
                vivado = Path(shutil.which("xvlog")).resolve().parents[1]
                run("glbl",["xvlog",vivado/"data/verilog/src/glbl.v"],folder)
                opts = ["-L","xpm","glbl"]
            run(test+"_elab",["xelab",top,*opts,"-s",test],folder)
            run(test,["xsim",test,"-runall"],folder)
            log = (output/(test+".log")).read_text()
            if not re.search("^"+marker,log,re.M) or re.search("^(Fatal|ERROR):",log,re.M):
                raise ValueError(test)
        run("edid",[sys.executable,here/"check_rx_edid.py",output/"protocol.log"])
        verify_codes(here,hdl,output,run)
        verify_limits(here,hdl,output,run)

    from concurrent.futures import ThreadPoolExecutor
    from evip_audio_matrix import RATES, ORDER, measure
    from review_evip_reports import review_implementation
    overrides = {int(p.name.rsplit("-", 1)[-1]):p for p in args.audio_dir}
    if len(overrides) != len(args.audio_dir) or set(overrides)-set(RATES):
        raise ValueError("Unknown or duplicate rate override")
    images={rate:overrides.get(rate, Path(args.audio_prefix + str(rate))).resolve() for rate in RATES}
    batch=["xsdb",str(here/"evip_scan.tcl"),"-batch"]
    captured={}
    def enqueue(label,folder,options,design):
        review_implementation(folder,design)
        image=folder/"loop.bit"
        captured[label]=(image,hashlib.sha256(image.read_bytes()).hexdigest())
        batch.extend([str(output/(label+".log")),str(1+len(options)),str(image),*options])
    def check_capture(label,cmd,folder):
        image=folder/"loop.bit"
        if captured[label]!=(image,hashlib.sha256(image.read_bytes()).hexdigest()):
            raise ValueError("Acquisition image mismatch")
    enqueue("dense",args.dense.resolve(),["-suite","dense","0"],"sd")
    enqueue("stress",args.stress.resolve(),["-suite","minN","0","maxN","0","jitter","0"],"sd")
    enqueue("colors",args.colors.resolve(),["-suite",*(v for c in COLOR_CODES for v in (f"sdcolor{c}","0"))],"sd")
    options=["-audio",*(v for m in ORDER for v in (m,"0"))]
    for rate,directory in images.items():
        enqueue(f"audio-{rate}",directory,options,"loop")
    enqueue("ycc444",args.ycc.resolve(),options,"loop")
    enqueue("board",loop,["-suite",*(v for i,m in enumerate(STEPS)
            for v in (m,str(SECONDS[m] if i==STEPS.index(m) else 0)))],"loop")
    with ThreadPoolExecutor(max_workers=1) as pool:
        checks = pool.submit(supplemental)
        run("batch",batch,loop)
        limits={label:measure_limits(getattr(args,label).resolve(),output,check_capture,label)
                for label in ("dense","stress")}
        colors=measure_colors(args.colors.resolve(),output,check_capture)
        audio = {}
        for rate,image_dir in images.items():
            audio[rate] = measure(image_dir, rate, output, start+295,
                                  captured=captured[f"audio-{rate}"])["bitstream_sha256"]
        ycc = measure(args.ycc.resolve(), 48000, output, start+295, ycc=True,captured=captured["ycc444"])
        checks.result()
    if len(set(audio.values())) != len(RATES):
        raise ValueError("Duplicate audio images")
    digest = hashlib.sha256((loop/"loop.bit").read_bytes()).hexdigest()
    data = {"bitstream_sha256":digest, "steps":[]}
    check_capture("board",None,loop)
    timing = (loop/"timing.rpt").read_text()
    margins = list(map(float,re.search(r"WNS\(ns\).*?\n[^\n]*\n\s*([-0-9. \t]+)",timing)[1].split()))
    for i,(mode,seconds,rows) in enumerate(read_steps(output/"board.log")):
        data["steps"].append({"mode":mode, "rows":rows[:3]})
        validate_step(i,rows[:3])
        if int(seconds):
            goal = math.floor(SECONDS[mode]*frame_rate(mode))
            counts = verify(rows,goal,mode)
            result = dict(samples=rows, mode=mode, required_frames=goal, counts=counts,
                          bitstream_sha256=digest, timing=margins)
            (output/(mode+".json")).write_text(json.dumps(result,indent=2))
    (output/"switches.json").write_text(json.dumps(data,indent=2))
    validate_transitions(data, digest)
    run("review",[sys.executable,here/"review_evip_reports.py","--tx",args.tx.resolve(),
                  "--rx",args.rx.resolve(),"--loop",loop,"--sd",sd,"--samples",output])
    elapsed = time.monotonic()-start
    if hashlib.sha256((loop/"loop.bit").read_bytes()).hexdigest()!=digest:
        raise ValueError("Loop image changed")
    if elapsed >= 300:
        raise TimeoutError(elapsed)
    directories={label:str(path.parent.relative_to(root)) for label,(path,_) in captured.items()}
    directories.update({k:str(getattr(args,k).resolve().relative_to(root)) for k in ("tx","rx","sd")})
    (output/"result.json").write_text(json.dumps(dict(seconds=elapsed,bitstream_sha256=digest,directories=directories,
            modes=SECONDS,transitions=len(STEPS)-1,sd_sha256=sd_digest,sd_steps=SD_STEPS,
            ycc_sha256=ycc["bitstream_sha256"],ycc_modes=len(ycc["counts"]),
            sd_colors_sha256=colors["bitstream_sha256"],sd_colors=len(colors["counts"]),
            limits=limits,manual_audio_verified=False,external_clock_verified=False,
            audio_images=audio,audio_combinations=(len(audio)+1)*len(MODES),automated_pass=True,cts_complete=False),indent=2))
    print("AUTOMATED_PASS",elapsed,"CTS_INCOMPLETE",flush=True)


if __name__ == "__main__":
    main()
