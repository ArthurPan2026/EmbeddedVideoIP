"""Compiled long-window regression. Keep evidence separate from XSim."""
from pathlib import Path
import os, sys, subprocess, json, hashlib, time
from rtl_manifest import bench_map

root = Path(__file__).resolve().parents[1]
base = root/"build/r40-verilator"
compiler = base/"pkg/verilator/bin/verilator"
benches = bench_map(root)

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def run(name):
    bench=benches[name]
    out=base/name
    out.mkdir(exist_ok=True)
    sources=[root/p for p in bench.sources]
    inputs={p.relative_to(root).as_posix():sha(p) for p in sources}
    start=time.monotonic()
    env=dict(os.environ,TMPDIR=str(out))
    with (out/"compile.log").open("w") as f:
        subprocess.run([compiler,"--binary","--timing","--assert","-Wno-fatal","--top-module",bench.top,
                        "-CFLAGS","-std=c++20","-j","1",*sources],cwd=out,env=env,stdout=f,stderr=subprocess.STDOUT,check=True,timeout=600)
    with (out/"run.log").open("w") as f:
        subprocess.run([out/"obj_dir"/("V"+bench.top)],cwd=out,env=env,stdout=f,
                       stderr=subprocess.STDOUT,check=True,timeout=bench.timeout_seconds)
    log=(out/"run.log").read_text(errors="replace")
    if not any(m in log for m in bench.success_markers) or "%Error" in log or "TEST_FAIL" in log:
        raise ValueError(log[-400:])
    if any(sha(root/p)!=h for p,h in inputs.items()):
        raise ValueError("source changed")
    outputs={p:sha(out/p) for p in ["run.log",*bench.artifacts]}
    record=dict(name=name,inputs=inputs,outputs=outputs,seconds=time.monotonic()-start,
                compiler=subprocess.check_output([compiler,"--version"],text=True).strip())
    (out/"verified.json").write_text(json.dumps(record,indent=2))
    print("COMPILED_PASS", name,round(record["seconds"],2),flush=True)

if __name__=="__main__":
    names=sys.argv[1:] or [n for n in benches if n.endswith("_phase") and "cts730" in n]
    failed=[]
    for name in names:
        try:
            run(name)
        except Exception as exc:
            print(name,str(exc)[-250:],flush=True)
            failed.append(name)
    if failed:
        sys.exit(str(failed))
