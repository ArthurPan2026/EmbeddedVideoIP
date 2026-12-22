"""Run the v3 clock, PCM and rate regressions in FPGAFlow stage storage."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
HDL = ROOT / "ip/video_pipeline_1_0/hdl"
RTL = ROOT / "tests/rtl"
CASES = {
    "tb_evip_rate_monitor": "RATE_MONITOR_PASS",
    "tb_evip_audio_playout": "PLAYOUT_PASS",
    "tb_evip_rx_reference": "RX_REFERENCE_PASS",
    "tb_evip_ref_bridge": "REF_BRIDGE_PASS",
    "tb_evip_forward": "FORWARD_PASS",
    "tb_evip_engine": "TEST_PASS managed seven rates",
}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("kind", choices=("formal","xsim"))
    args = parser.parse_args()
    out = Path(os.environ["FPGA_FLOW_OUTPUT_DIR"]).resolve() / ("v3-" + args.kind)
    out.mkdir(exist_ok=True,parents=True)
    durations = {}

    def run(name, cmd, marker="", cwd=out):
        start = time.monotonic()
        path = out / (name + ".log")
        with path.open("wb") as log:
            result = subprocess.run(cmd, cwd=cwd, stdout=log, stderr=subprocess.STDOUT)
        text = path.read_text(errors="replace")
        if result.returncode or marker not in text or re.search(r"^(Fatal|ERROR):",text,re.M):
            raise RuntimeError(f"{path}\n{text[-1400:]}")
        durations[name] = round(time.monotonic()-start, 2)
        print(name, durations[name], flush=True)

    if args.kind == "xsim":
        vivado = Path(shutil.which("vivado")).resolve().parent.parent
        run("glbl",["xvlog",vivado/"data/verilog/src/glbl.v"])
        files = [HDL / "evip_modes.sv", HDL / "evip_rx_stream.sv", HDL / "evip_rate_monitor.sv"]
        for pattern in ("evip_audio*.sv","audio*.sv","hdmi*.sv"):
            files.extend(sorted(HDL.glob(pattern)))
        run("compile", ["xvlog","-sv",*files,*(RTL/(case+".sv") for case in CASES)])
        for case,marker in CASES.items():
            options = ["-L","xpm","-a","-R",case,"glbl"] if case=="tb_evip_forward" else ["-a","-R",case]
            run(case, ["xelab",*options],marker)
    else:
        run("base", [sys.executable,"tests/formal/run_evip_formal.py","--jobs","2"],
            "11/11 formal targets PASSED", ROOT)
        for name in ("evip_playout","hdmi_fractional_cts","evip_fifo_cdc"):
            run(name, ["sby","-f","--prefix",out/name,f"tests/formal/{name}.sby"],"DONE (PASS",ROOT)
            for task in ("prove","cover"):
                if (out/(name+"_"+task)/"status").read_text().split()[0] != "PASS":
                    raise RuntimeError(f"{name} {task} failed")
    (out/"elapsed.json").write_text(json.dumps(durations,indent=2))
    print("AUDIO_V3_"+args.kind.upper()+"_PASS")


if __name__ == "__main__":
    main()
