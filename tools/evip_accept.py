"""Run the timed board suite, then independently audit prepared simulation and raw board evidence."""
import sys,subprocess,os,json,time
from pathlib import Path
from review_evip_reports import review_implementation

ROOT=Path(__file__).resolve().parents[1]
TOOLS=ROOT/"tools"
def main():
    os.chdir(ROOT)
    start=time.monotonic()
    out=ROOT/"build/V2.1-audit"
    out.mkdir(exist_ok=True)
    args=[sys.executable,TOOLS/"evip_board.py","--audio-prefix","build/r43-"]
    folders={"tx":"r43-tx","rx":"r43-rx","sd":"r43-sd","loop":"r43-loop","colors":"r43-colors",
             "dense":"r43-dense","stress":"r43-stress","ycc":"r43-ycc"}
    for name,s in folders.items():
        args.extend(["--"+name,"build/"+s])
    args+=sys.argv[1:]
    env=dict(os.environ,TMPDIR=str(out))
    with (out/"board-run.log").open("w") as f:
        subprocess.run(args,env=env,stdout=f,stderr=subprocess.STDOUT,check=True,timeout=300)
    elapsed=time.monotonic()-start
    suite=Path((out/"board-run.log").read_text().splitlines()[0])
    print(suite,elapsed,flush=True)
    if elapsed>=300:
        raise TimeoutError(elapsed)
    (out/"invocation.json").write_text(json.dumps(dict(argv=list(map(str,args)),suite=str(suite),
                    board_wall_seconds=elapsed),indent=2))
    with (out/"negative.log").open("w") as f:
        subprocess.run([sys.executable,TOOLS/"evip_negative.py",*(suite/(n+".log") for n in ("dense","stress","colors"))],
                       check=True,stdout=f,env=env)
    subprocess.run([sys.executable,TOOLS/"evip_cts_report.py",out,"--board",suite],check=True,env=env)
    print("Evidence audit finished. No certification claimed.")
if __name__=="__main__":
    main()
