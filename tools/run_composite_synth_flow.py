#!/usr/bin/env python3
"""Run the composite-audio synthesis profile from a verified package dependency."""

from __future__ import annotations

import json
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys


ROOT = Path(__file__).resolve().parents[1]
PROFILE = "composite_audio_on"
PART = "xc7z020clg400-1"
REPORTS = (
    "utilization.rpt",
    "timing_summary.rpt",
    "clock_interaction.rpt",
    "ignored_timing_exceptions.rpt",
    "methodology.rpt",
    "cdc.rpt",
    "bus_skew.rpt",
    "embedded_video_ip.dcp",
    "qor.json",
)


def package_path_from_dependency() -> Path:
    raw = os.environ.get("FPGA_FLOW_DEPENDENCIES_JSON", "{}")
    dependencies = json.loads(raw)
    package = dependencies.get("package")
    outputs = package.get("outputs") if isinstance(package, dict) else None
    if not isinstance(outputs, dict):
        raise RuntimeError("Flow did not provide the successful package dependency outputs")

    candidates: set[str] = set()
    for relative in outputs:
        normalized = str(relative).replace("\\", "/")
        marker = "/packages/ip_repo"
        if normalized.endswith(marker):
            candidates.add(normalized)
        elif marker + "/" in normalized:
            candidates.add(normalized.split(marker + "/", 1)[0] + marker)
    if len(candidates) != 1:
        raise RuntimeError(f"expected one package repository dependency, found: {sorted(candidates)}")

    candidate_path = ROOT / next(iter(candidates))
    if candidate_path.is_symlink():
        raise RuntimeError(f"refusing symlinked package repository dependency: {candidate_path}")
    source = candidate_path.resolve(strict=True)
    if not source.is_relative_to(ROOT.resolve(strict=True)) or not source.is_dir():
        raise RuntimeError(f"unsafe package repository dependency path: {source}")
    return source


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--profile", choices=("composite_audio_on", "composite_audio_on_ycbcr"), default=PROFILE)
    args = parser.parse_args()
    profile = args.profile
    output_root = Path(os.environ.get("FPGA_FLOW_OUTPUT_DIR", ROOT / "build/fpga-flow")).resolve()
    destination = output_root / "packages/ip_repo"
    if destination.exists() or destination.is_symlink():
        raise RuntimeError(f"refusing to replace existing Flow package workspace: {destination}")
    destination.parent.mkdir(parents=True, exist_ok=True)
    source = package_path_from_dependency()
    shutil.copytree(source, destination, symlinks=False)
    print(f"[COMPOSITE-SYNTH-PACKAGE] staged verified dependency from {source}", flush=True)

    subprocess.run(
        [sys.executable, str(ROOT / "tools/video_flow.py"), "synth", "--profile", profile],
        cwd=ROOT,
        check=True,
    )

    report_dir = output_root / "synth" / PART / "profiles" / profile
    missing = [name for name in REPORTS if not (report_dir / name).is_file()]
    if missing:
        raise RuntimeError(f"composite audio synthesis is missing reports: {missing}")
    print(f"EMBEDDED_VIDEO_IP_SYNTH_PASS: profile={profile}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
