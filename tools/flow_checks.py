"""FPGAFlow producer stages for standalone manuals and RX digital checks."""
from __future__ import annotations

import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

TOOLS = Path(__file__).resolve().parent
ROOT = TOOLS.parent


def manuals(output: Path) -> None:
    sys.path.insert(0, os.environ["FPGA_FLOW_PYTHONPATH"])
    from fpga_flow.ip_docs import run_docs

    report = run_docs(ROOT / "fpga-project.toml", "build", stage_dir=output)
    if report["status"] != "pass":
        raise ValueError(report["errors"])
    for lang, name in (("en", "product-guide.pdf"), ("zh-CN", "product-guide.zh-CN.pdf")):
        source = Path(report["outputs"][lang])
        if source.name != name or not source.read_bytes().startswith(b"%PDF-"):
            raise ValueError(f"Expected PDF output for {lang}")
        source.rename(output / name)
    print("PRODUCT_GUIDES_PASS")


def rx(output: Path) -> None:
    hdl = ROOT / "ip/video_pipeline_1_0/hdl"
    vivado = shutil.which(os.environ.get("VIVADO_BIN", "vivado"))
    if not vivado:
        raise ValueError("Cannot locate XSim next to the configured Vivado executable")
    binaries = Path(vivado).absolute().parent

    def run(log: str, *command: str | Path) -> str:
        path = output / log
        with path.open("wb") as stream:
            result = subprocess.run(command, cwd=output, stdout=stream, stderr=subprocess.STDOUT)
        text = path.read_text(encoding="utf-8", errors="replace")
        if result.returncode or re.search(r"^(Fatal|ERROR):", text, re.M):
            raise ValueError(f"Failed {path}:\n{text[-1600:]}")
        return text

    run("compile.log", binaries / "xvlog", "-sv", hdl / "evip_modes.sv",
        hdl / "hdmi_bch_ecc.sv", hdl / "evip_rx_decode.sv", hdl / "evip_rx_edid.sv",
        TOOLS / "tb_evip_edid_rom.sv", TOOLS / "tb_evip_rx.sv")
    run("elaborate.log", binaries / "xelab", "tb_evip_rx", "-s", "protocol")
    protocol = run("protocol.log", binaries / "xsim", "protocol", "-runall")
    if not re.search(r"^PASS 64 BCH bits, .*DDC 256 bytes, HPD\s*$", protocol, re.M):
        raise ValueError("RX protocol simulation did not reach its final assertion")
    # The independent EDID checker uses assertions. Isolated mode ignores PYTHONOPTIMIZE.
    edid = run("edid.log", sys.executable, "-I", TOOLS / "check_rx_edid.py", output / "protocol.log")
    if not re.search(r"^EDID_PROFILE_PASS: 4 profiles,", edid, re.M):
        raise ValueError("Expected EDID results for all four initial banks")
    print("RX_PROTOCOL_AND_EDID_PASS")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("stage", choices=("manuals", "rx"))
    args = parser.parse_args()
    workspace = Path(os.environ["FPGA_FLOW_OUTPUT_DIR"]).resolve()
    if not workspace.is_relative_to(ROOT / "build"):
        raise ValueError("Run stages inside the project build directory")
    destination = workspace / ("manuals" if args.stage == "manuals" else "tests/rx")
    destination.mkdir(parents=True, exist_ok=True)
    (manuals if args.stage == "manuals" else rx)(destination)
