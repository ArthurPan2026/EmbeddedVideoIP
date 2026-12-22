#!/usr/bin/env python3
"""Cross-check saved HDMI CTS 7-30 RTL traces against the exact Python model."""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import sys
from pathlib import Path

from cts730_model import analyze, compare_bench_log, read_trace, self_test


DEFAULT_BENCHES = (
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


def find_trace_root(root: Path, benches: tuple[str, ...] | list[str]) -> Path:
    logical_root = root / "build/fpga-flow/tests/rtl"
    if all(
        (logical_root / name / artifact).is_file()
        for name in benches
        for artifact in ("run.log", "cts730_packet_trace.csv")
    ):
        return logical_root

    runs_root = root / "build/fpga-flow/runs"
    candidates: list[tuple[int, Path]] = []
    first_bench = benches[0]
    for state in runs_root.glob(f"*/work/tests/rtl/{first_bench}/bench.json"):
        work_root = state.parents[3]
        trace_root = work_root / "tests/rtl"
        if all(
            (trace_root / name / artifact).is_file()
            for name in benches
            for artifact in ("run.log", "cts730_packet_trace.csv")
        ):
            candidates.append((state.stat().st_mtime_ns, trace_root))
    if not candidates:
        raise FileNotFoundError(
            "no complete Flow run workspace contains every CTS trace and run log"
        )
    return max(candidates, key=lambda item: item[0])[1]


def validate_one(trace_root: Path, name: str) -> dict[str, object]:
    run_dir = trace_root / name
    trace_path = run_dir / "cts730_packet_trace.csv"
    log_path = run_dir / "run.log"
    text = log_path.read_text(encoding="utf-8", errors="replace")
    geometry = re.search(r"CTS730_RESULT .*?PCLK=(\d+).*?H_TOTAL=(\d+)", text)
    if not geometry:
        raise ValueError(f"missing pixel-clock geometry in {log_path}")
    pixel_clock_hz, horizontal_total = map(int, geometry.groups())
    result = analyze(read_trace(trace_path), pclk_hz=pixel_clock_hz, h_total=horizontal_total)
    comparison = compare_bench_log(result, log_path)

    counters = re.search(r"accepted_in_Ts=(\d+).*?transmitted_in_Ts=(\d+)", text)
    if not counters:
        raise ValueError(f"missing sample counters in {log_path}")
    accepted_in_window, transmitted_in_window = map(int, counters.groups())
    if result["accepted_samples"] != accepted_in_window:
        raise AssertionError(
            f"trace/RTL accepted sample count differs for {name}: "
            f"{result['accepted_samples']} != {accepted_in_window}"
        )
    if result["samples"] != transmitted_in_window:
        raise AssertionError(
            f"trace/RTL transmitted sample count differs for {name}: "
            f"{result['samples']} != {transmitted_in_window}"
        )
    if not result["cts_pass"]:
        raise AssertionError(f"CTS 7-30 limit exceeded for {name}: {result}")
    if not result["two_thirds_pass"]:
        raise AssertionError(f"strict two-thirds project target missed for {name}: {result}")
    if result["frame_marker_errors"] != 0:
        raise AssertionError(f"IEC 60958 B-marker check failed for {name}: {result}")

    return {
        "bench": name,
        "trace_sha256": hashlib.sha256(trace_path.read_bytes()).hexdigest(),
        "result": result,
        "rtl_comparison": comparison,
    }


def dependency_traces(root, stage, benches):
    """Use only this stage's verified predecessor, never the newest directory."""
    outputs = json.loads(os.environ["FPGA_FLOW_DEPENDENCIES_JSON"])[stage]["outputs"]
    required = {(name, leaf) for name in benches for leaf in
                ("run.log", "bench.json", "cts730_packet_trace.csv")}
    parents = set()
    for relative, digest in outputs.items():
        path = root / relative
        key = (path.parent.name, path.name)
        if key not in required:
            raise ValueError(f"unexpected or duplicate dependency output: {path}")
        if path.is_symlink() or not path.resolve(strict=True).is_relative_to((root/"build").resolve()):
            raise ValueError(f"invalid trace path: {path}")
        if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            raise ValueError(f"changed dependency output: {path}")
        parents.add(path.parent.parent)
        required.remove(key)
    if required or len(parents) != 1:
        raise ValueError(f"incomplete or mixed CTS trace roots: {required}, {parents}")
    return parents.pop()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--bench", action="append", dest="benches")
    parser.add_argument("--output", type=Path,
                        default=Path("tests/cts730_model_validation.json"))
    parser.add_argument("--dependency")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()

    if args.self_test:
        self_test()
    benches = args.benches or list(DEFAULT_BENCHES)
    trace_root = (dependency_traces(args.root, args.dependency, benches)
                  if args.dependency else find_trace_root(args.root, benches))
    results = [validate_one(trace_root, name) for name in benches]
    report = {
        "status": "passed",
        "self_test": "passed" if args.self_test else "not_requested",
        "strict_project_target": "peak_deviation < (2/3) * CTS_7_30_limit",
        "bench_count": len(results),
        "benches": results,
    }
    output_root = Path(os.environ.get("FPGA_FLOW_OUTPUT_DIR", args.root / "build/fpga-flow"))
    output_path = args.output if args.output.is_absolute() else output_root / args.output
    output_path.parent.mkdir(parents=True, exist_ok=True)
    temporary = output_path.with_suffix(output_path.suffix + ".tmp")
    temporary.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    temporary.replace(output_path)
    print(json.dumps(report, indent=2, sort_keys=True))
    print("CTS730_MODEL_CROSSCHECK_PASS")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (AssertionError, OSError, ValueError) as exc:
        print(f"CTS730_MODEL_CROSSCHECK_FAIL: {exc}", file=sys.stderr)
        raise SystemExit(1)
