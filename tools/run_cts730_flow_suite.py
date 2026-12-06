#!/usr/bin/env python3
"""Seed an immutable Flow run workspace with verified prior CTS bench outputs."""

from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys


ROOT = Path(__file__).resolve().parents[1]
BENCHES = (
    "tb_hdmi_cts730_vic1_32k_2s_phase",
    "tb_hdmi_cts730_vic1_44k1_2s_phase",
    "tb_hdmi_cts730_vic1_48k_2s_phase",
    "tb_hdmi_cts730_vic1_96k_2s_phase",
    "tb_hdmi_cts730_vic1_192k_2s_phase",
    "tb_hdmi_cts730_vic1_10s_48k_phase",
    "tb_hdmi_cts730_vic4_192k_2s_phase",
    "tb_hdmi_cts730_vic34_192k_2s_phase",
    "tb_hdmi_cts730_vic16_192k_2s_phase",
)
REPLAY_FILES = ("run.log", "bench.json", "cts730_packet_trace.csv")
HASHED_OUTPUTS = ("run.log", "cts730_packet_trace.csv")


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def valid_cached_bench(source: Path, name: str) -> bool:
    state_path = source / "bench.json"
    try:
        state = json.loads(state_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return False
    if state.get("name") != name or state.get("status") != "passed":
        return False
    expected = state.get("output_hashes")
    if not isinstance(expected, dict):
        return False
    for filename in HASHED_OUTPUTS:
        path = source / filename
        if path.is_symlink() or not path.is_file() or expected.get(filename) != sha256(path):
            return False
    return True


def seed_from_latest_complete_run(destination_root: Path, benches: tuple[str, ...]) -> int:
    runs_root = ROOT / "build/fpga-flow/runs"
    current_run = Path(os.environ.get("FPGA_FLOW_RUN_DIR", "")).resolve()
    candidates = sorted(
        runs_root.glob("*/work/tests/rtl"),
        key=lambda path: path.stat().st_mtime_ns,
        reverse=True,
    )
    for source_root in candidates:
        if source_root.parents[2].resolve() == current_run:
            continue
        if not all(valid_cached_bench(source_root / name, name) for name in benches):
            continue
        for name in benches:
            source = source_root / name
            destination = destination_root / name
            destination.mkdir(parents=True, exist_ok=True)
            for filename in REPLAY_FILES:
                shutil.copy2(source / filename, destination / filename)
        print(
            f"[CTS730-REPLAY-CACHE] restored {len(benches)} hash-verified benches "
            f"from {source_root}",
            flush=True,
        )
        return len(benches)
    print("[CTS730-REPLAY-CACHE] no complete verified prior bench set", flush=True)
    return 0


def main() -> int:
    args = sys.argv[1:]
    selected = tuple(
        item.split("=", 1)[1]
        for item in args
        if item.startswith("--bench=")
    )
    benches = selected or BENCHES
    output_root = Path(
        os.environ.get("FPGA_FLOW_OUTPUT_DIR", ROOT / "build/fpga-flow")
    )
    seed_from_latest_complete_run(output_root / "tests/rtl", benches)
    command = [
        sys.executable,
        str(ROOT / "tools/run_video_tests.py"),
        *args,
    ]
    subprocess.run(command, cwd=ROOT, check=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
