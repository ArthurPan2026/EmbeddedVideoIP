"""Collect reproducible evidence without Vivado and simulator scratch trees."""
from pathlib import Path
import tarfile,json,subprocess,tomllib,zipfile,re
from evip_cts_report import sha, read, ROOT, BUILD

def collect(check_flow=False):
    audit=BUILD/"V2.1-audit"
    files=set()
    paths={audit:"report",BUILD/"r40-frequency":"frequency"}
    def add(p,digest=None):
        if not p.is_file() or (digest and sha(p)!=digest):
            raise ValueError(p)
        files.add(p.relative_to(ROOT))
    def gather(base,*patterns):
        for pattern in patterns:
            for p in base.glob(pattern):
                if p.is_file():
                    add(p)
    add(ROOT/"VERSION")
    flow=BUILD/"V2.1-final"
    run_ids=dict(re.findall(r"阶段 (package|release) succeeded run_id=([\w-]+)",(flow/"build.log").read_text()))
    runs=BUILD/"fpga-flow/runs"
    release=runs/run_ids["release"]/"work/artifacts/releases"
    logs=runs/run_ids["package"]/"work/logs"
    paths.update({release:"packages",logs:"flow/catalog",flow:"flow"})
    if "mode_masks=256 mode_dvi_audio_states=512" not in (logs/"ip_catalog.log").read_text():
        raise ValueError("Incomplete Vivado catalog coverage")
    add(logs/"ip_catalog.log")
    for name in ("fpga-flow-tests.log","host-tools.log","manifest-validation.log","install.log","build.log"):
        add(flow/name)
    if "OK (skipped=5)" not in (flow/"fpga-flow-tests.log").read_text():
        raise ValueError("FPGAFlow regression")
    wheel,=flow.glob("fpga_flow-1.4.1-*.whl")
    add(wheel)
    with zipfile.ZipFile(wheel) as z:
        catalog=tomllib.loads(z.read("fpga_flow/catalog/EmbeddedVideoIP.toml").decode())
    spec=tomllib.loads((ROOT/"contracts/ip-manifest.toml").read_text())
    if {k:v for k,v in catalog.items() if k not in ("ip_hash","ps_hash")}!=spec:
        raise ValueError("FPGAFlow catalog differs from IP manifest")
    add(release/"SHA256SUMS")
    for name in ("release-ip-metadata.json","release-ps-metadata.json","release-ps-readme.md"):
        add(release/name)
    checksums=dict((name,digest) for digest,name in
                   (row.split("  ",1) for row in (release/"SHA256SUMS").read_text().splitlines()))
    if checksums!={catalog[k+"_asset"]:catalog[k+"_hash"] for k in ("ip","ps")}:
        raise ValueError("Release checksum list differs from the installed catalog")
    for key in ("ip","ps"):
        archive=release/catalog[key+"_asset"]
        add(archive,catalog[key+"_hash"])
        with zipfile.ZipFile(archive) as z:
            if key=="ip":
                metadata=json.loads(z.read(str(Path(catalog["component_xml_path"]).with_name("PACKAGE_METADATA.json"))))
                for path,digest in metadata["canonical_source"]["files"].items():
                    add(ROOT/path,digest)
            else:
                for path in (ROOT/"software").rglob("*"):
                    if path.suffix in (".c",".h",".inc"):
                        member,=[s for s in z.namelist() if s.endswith("/"+path.name)]
                        if z.read(member)!=path.read_bytes():
                            raise ValueError(path)
    for profile,expected in (("tx","RX=0 AUDIO=1 MASK=511"),("rx","RX=1 AUDIO=1 MASK=511"),("dvi","RX=0 AUDIO=0 MASK=1")):
        d=flow/profile
        paths[d]="flow/"+profile
        paths[d/".fpga-flow-ip"]="flow/"+profile+"/.fpga-flow-ip"
        log=(d/"check.log").read_text()
        if ("VIDEO_PROFILE "+expected not in log or "\nIP_CATALOG_SMOKE_OK\n" not in log or
            re.search(r"^(ERROR|CRITICAL WARNING|WARNING):",log,re.M) or
            read(d/"fpga-flow.lock")["packages"]["EmbeddedVideoIP"]["spec"]!=catalog):
            raise ValueError(profile)
        for name in ("check.log","fpga-flow.lock","installed.log",".fpga-flow-ip/drivers.json",".fpga-flow-ip/integrate.tcl"):
            add(d/name)
    if check_flow:
        print("FLOW_EVIDENCE_PASS",len(files))
        return
    result=read(audit/"audit.json")
    suite=Path(read(audit/"invocation.json")["suite"])
    paths[suite]="board"
    if not result["suite"]["automated_pass"] or result["counts"].get("NOT_TESTED"):
        raise ValueError("Incomplete engineering evidence")
    for key,digest in result["inputs"].items():
        add(ROOT/key,digest)
    for key,digest in result["board"].items():
        add(suite/key,digest)
    for bench,record in result["rtl"].items():
        d=ROOT/record["folder"]
        paths[d]="rtl/"+bench
        for key,digest in record["outputs"].items():
            add(d/key,digest)
        gather(d,"bench.json","verified.json","compile.log","run.log")
    for key,record in result["comparison_failures"].items():
        d=BUILD/"r40-verilator"/key
        paths[d]="comparisons/"+key
        add(d/"run.log",record["sha256"])
        gather(d,"compile.log","*.csv")
    for role,folder in result["suite"]["directories"].items():
        paths[ROOT/folder]="images/"+role
        gather(ROOT/folder,"*.rpt","loop.bit","batch.log","vivado.log","sources.sha256","origin.json")
        if (ROOT/folder/"origin.json").exists():
            base=ROOT/read(ROOT/folder/"origin.json")["base"]
            paths[base]="images/"+role+"/stages"
            gather(base,"synth_*.rpt","placed_*.rpt")
    deep=BUILD/"V2.1-deep"
    dual=BUILD/"dual25"
    add(deep/"formal.json")
    add(deep/"example.log")
    paths.update({deep:"deep",dual:"images/dual-clock"})
    from evip_board import read_steps, MODES
    from review_evip_reports import review_implementation
    review_implementation(dual,"loop")
    subprocess.run(["sha256sum","--quiet","-c","sources.sha256"],cwd=dual,check=True)
    gather(dual,"*.rpt","loop.bit","batch.log","vivado.log","sources.sha256")
    steps=list(read_steps(deep/"dual25_scan.log"))
    if len(steps)!=9 or {m for m,_,_ in steps}!=set(MODES):
        raise ValueError("Missing dual-clock mode")
    for mode,seconds,rows in steps:
        code,hz,vic,w,h,ht,vt=MODES[mode]
        if seconds!=3 or len(rows)!=6 or any(
                len(r)!=20 or r[5]>>28!=code or r[5]&255!=251 or
                r[8:10]!=[h<<16|w,vt<<16|ht] or r[12]>>24!=vic or
                any(r[i] for i in (2,4,7,11,16,17,18)) for r in rows):
            raise ValueError(("dual-clock snapshots",mode))
        if any(b[i]<=a[i] for a,b in zip(rows,rows[1:]) for i in (1,3,10,15)):
            raise ValueError(("stopped stream",mode))
    for name,marker in (("host.log","Ran 59 tests"),("model-tx.log","AUDIT_PASS"),
                        ("model-rx.log","RX_MODEL_CHECK_PASS modes=6"),("crystal.log","DUAL_CRYSTAL_TELEMETRY_PASS"),
                        ("sim_acr_check/xsim.log","ACR_RECOVERY_ALL_PASS cases=8 direct_checks=PASS"),
                        ("sim_rx_check/xsim.log","PASS 64 BCH bits")):
        log=deep/name
        paths[log.parent]="deep/"+str(log.parent.relative_to(deep))
        data=log.read_text()
        if marker not in data or "Fatal:" in data or (name=="host.log" and not data.strip().endswith("OK")) or (
                name=="model-tx.log" and data.count(marker)!=6):
            raise ValueError(name)
        add(log)
    for name in ("dual25_scan.log","dual25_diag.log","dual25_board_test.tcl","parse_dual25.py"):
        add(deep/name)
    paths[deep/"wire_audit"]="deep/tx"
    paths[deep/"wire_audit_check"]="deep/rx"
    for capture in (deep/"wire_audit").glob("*.hex"):
        if capture.name!="rx_vectors.hex":
            add(capture)
    for name in ("rx_vectors.hex","rx_observed.log"):
        add(deep/"wire_audit_check"/name)
    gather(ROOT/"docs","integration*.md","architecture*.md","validation*.md")
    gather(ROOT/"docs/figures","*.drawio","*.svg")
    gather(ROOT/"LICENSES","*.txt","README*.md")
    gather(ROOT,"README*.md")
    for stem in ("ip-package-quickstart","compatibility","composite-ip-api","register-map"):
        gather(ROOT/"docs",stem+"*.md")
    gather(ROOT/"ip/video_pipeline_1_0/constraints","*.xdc")
    for lang, suf in (("zh", ".zh-CN"), ("en", "")):
        add(ROOT/"docs"/f"evip-cts-v2.1{suf}.md")
        add(ROOT/"docs"/f"evip-cts-v2.1-matrix{suf}.md",sha(audit/("matrix."+lang+".md")))
    vendor=BUILD/"r15-package/repo/ArthurPanFPGA/embedded_video_ip/src"
    paths[vendor]="vendor"
    for name in ("v_axi4s_vid_out_v4_0_vl_rfs.v","embedded_video_ip_video_out_video_out_0.v"):
        add(vendor/name)
    for name,args in [("HEAD",["git","rev-parse","HEAD"]),("vivado-version.txt",["vivado","-version"])]:
        (audit/name).write_bytes(subprocess.check_output(args,cwd=ROOT))
    for name in ("HEAD","vivado-version.txt","matrix.zh.md","matrix.en.md","audit.json",
                 "negative.log","board-run.log","invocation.json"):
        add(audit/name)
    def mapped(p):
        return Path(paths.get((ROOT/p).parent,p.parent))/p.name
    index=audit/"archive-paths.json"
    entries={mapped(p).as_posix():p.as_posix() for p in files}
    if len(entries)!=len(files):
        raise ValueError("archive path collision")
    index.write_text(json.dumps(entries,sort_keys=True,indent=2))
    add(index)
    manifest=audit/"SHA256SUMS"
    manifest.write_text("".join(f"{sha(ROOT/p)}  {mapped(p).as_posix()}\n" for p in sorted(files)))
    add(manifest)
    archive=BUILD/"EmbeddedVideoIP-V2.1-evidence.tar.gz"
    with tarfile.open(archive,"w:gz",compresslevel=4) as tar:
        for p in sorted(files):
            tar.add(ROOT/p,arcname="SHA256SUMS" if p==manifest.relative_to(ROOT) else mapped(p).as_posix(),recursive=False)
    print(len(files),archive.stat().st_size,sha(archive))

if __name__=="__main__":
    collect()
