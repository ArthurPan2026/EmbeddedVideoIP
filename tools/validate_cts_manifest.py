#!/usr/bin/env python3
"""Validate the HDMI CTS contract against the Flow suite and bench declarations."""
from __future__ import annotations

import json
from pathlib import Path
import tomllib


ROOT = Path(__file__).resolve().parents[1]


def main() -> int:
    project = tomllib.loads((ROOT / "fpga-project.toml").read_text(encoding="utf-8"))
    contract = json.loads(
        (ROOT / "contracts/hdmi_source_cts.json").read_text(encoding="utf-8")
    )
    workflow = project["workflow"]
    stages = workflow["stages"]
    suites = workflow["suites"]
    tests = project["tests"]
    bench_entries = tests["bench"]
    bench_names = [entry["name"] for entry in bench_entries]
    if len(bench_names) != len(set(bench_names)):
        raise SystemExit("duplicate tests.bench name")

    required = project["release"]["required_suites"]
    if set(required) != set(contract["suite_policy"]["release_required_suites"]):
        raise SystemExit("release required suites disagree with HDMI CTS contract")
    if not set(required).issubset(suites):
        raise SystemExit("release policy references an unknown workflow suite")
    target = contract["suite_policy"].get("long_cts_tuples", {}).get("7-30_project_target", {}).get("peak_to_limit", {})
    if (target.get("operator"), target.get("numerator"), target.get("denominator")) != ("<", 2, 3):
        raise SystemExit("project CTS 7-30 target must be strictly below two-thirds of the standard limit")
    if "audio_cts_model_crosscheck" not in suites.get("audio-cts-long", []):
        raise SystemExit("audio-cts-long must include the exact RTL/model CTS cross-check")

    # 480p48 is shared by ACR and jitter. A VGA endurance run cannot replace it.
    expected = {"7-29": {"tb_evip_sd_32000", "tb_evip_sd_44100", "tb_evip_sd_48000"},
                "7-30": {"tb_hdmi_cts730_vic1_192k_2s_phase", "tb_evip_sd_48000"}}
    actual = {row["id"]: set(row["model_evidence_benches"]) for row in contract["tests"]
              if row["id"] in expected}
    if expected != actual:
        raise SystemExit("CTS evidence does not match the selected 480p/VGA combinations")
    for suite in ("audio-cts-long", "audio-cts-vga", "audio-cts-soak", "audio-cts-hd"):
        runs, model = suites[suite]
        assigned = {row["name"] for row in bench_entries if row.get("suite") == suite}
        if suite == "audio-cts-long" and assigned != set.union(*expected.values()):
            raise SystemExit("wrong release CTS matrix")
        if stages[model]["needs"] != [runs]:
            raise SystemExit("missing CTS model dependency")
        for stage in (runs,model):
            selected = [x[8:] for x in stages[stage]["command"] if x.startswith("--bench=")]
            if len(selected)!=len(assigned) or set(selected)!=assigned:
                raise SystemExit(f"duplicate or missing vectors for {stage}")

    for suite, members in suites.items():
        if not members:
            raise SystemExit(f"workflow suite {suite!r} has no stages")
        for member in members:
            if member not in stages:
                raise SystemExit(f"workflow suite {suite!r} references missing stage {member!r}")

    suite_stages = tests.get("suite_stages", {})
    for suite, stage in suite_stages.items():
        if suite not in suites:
            raise SystemExit(f"tests.suite_stages references unknown suite {suite!r}")
        if stage not in stages:
            raise SystemExit(f"tests.suite_stages[{suite!r}] references missing stage {stage!r}")

    for entry in bench_entries:
        suite = entry.get("suite")
        if suite is not None:
            if suite not in suites:
                raise SystemExit(f"bench {entry['name']!r} uses unknown suite {suite!r}")
            if suite not in suite_stages and "default" not in suite_stages:
                raise SystemExit(f"bench suite {suite!r} has no tests.suite_stages or default mapping")

    for test in contract["tests"]:
        for field in ("model_evidence_benches", "planned_benches"):
            missing = set(test.get(field, [])) - set(bench_names)
            if missing:
                raise SystemExit(
                    f"CTS {test['id']} references undeclared benches: {sorted(missing)}"
                )

    extra_rate = contract["suite_policy"].get("additional_high_rate_stress", {})
    if extra_rate and extra_rate.get("bench") not in bench_names:
        raise SystemExit("additional high-rate stress references an undeclared bench")
    video_extension = contract["suite_policy"].get("additional_video_mode_extension", {})
    missing_video_benches = set(video_extension.get("bench_names", [])) - set(bench_names)
    if missing_video_benches:
        raise SystemExit(
            f"video-mode CTS extension references undeclared benches: {sorted(missing_video_benches)}"
        )

    if "tb_hdmi_audio_packets" not in bench_names:
        raise SystemExit("missing IEC 60958 packet bench")
    if "tb_hdmi_source_protocol_monitor" not in bench_names:
        raise SystemExit("missing HDMI source protocol monitor bench")
    if not stages["hdmi_source_protocol_monitor_regression"].get("outputs"):
        raise SystemExit("protocol monitor stage has no declared run artifacts")
    if project.get("iteration", {}).get("fast_suites") != []:
        raise SystemExit("fast_suites must remain empty; changed paths select scoped suites")

    print(
        "HDMI_CTS_MANIFEST_PASS: "
        f"{len(bench_names)} benches, {len(suites)} suites, "
        f"{len(required)} release suites"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
