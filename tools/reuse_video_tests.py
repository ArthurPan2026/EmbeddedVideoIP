"""Reuse only matching, hash-verified XSim evidence across Flow workspaces."""
import os
from pathlib import Path
import shutil
import sys

import run_video_tests as runner


def main():
    args=sys.argv[1:]
    if "--no-resume" in args or "--standard-xsim" in args or "--vivado-bin" not in args:
        return runner.main()
    selected={arg.split("=",1)[1] for arg in args if arg.startswith("--bench=")}
    vivado=Path(args[args.index("--vivado-bin")+1])
    version=runner._vivado_version(vivado)
    out=Path(os.environ["FPGA_FLOW_OUTPUT_DIR"]).resolve()/"tests/rtl"
    root=runner.ROOT/"build"
    runs=sorted((root/"fpga-flow/runs").glob("*/work/tests/rtl"),reverse=True)
    for bench in runner.load_manifest():
        if bench.name not in selected:
            continue
        dest=out/bench.name
        fp=runner._fingerprint(bench,vivado,version)
        if dest.exists():
            continue
        for prior in [*runs,root/"v3-directed/tests/rtl",root/"v3-sd-xsim/rtl"]:
            old=prior/bench.name
            if (old/"bench.json").is_symlink() or old.is_symlink() or not old.resolve().is_relative_to(root.resolve()):
                continue
            if not runner._resume_hit(bench,old,fp):
                continue
            dest.mkdir(parents=True)
            for item in ("run.log",*bench.artifacts,"bench.json"):
                (dest/item).parent.mkdir(parents=True,exist_ok=True)
                shutil.copyfile(old/item,dest/item)
            if not runner._resume_hit(bench,dest,fp):
                raise ValueError(f"Changed during copy: {old}")
            print("[VERIFIED-REUSE]",old,flush=True)
            break
    return runner.main()


if __name__=="__main__":
    raise SystemExit(main())
