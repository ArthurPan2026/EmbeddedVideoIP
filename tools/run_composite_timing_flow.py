#!/usr/bin/env python3
"""Route one composite checkpoint and sign off five static clock profiles."""

from __future__ import annotations

import argparse
from decimal import Decimal
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tomllib


ROOT = Path(__file__).resolve().parents[1]


def dependency_checkpoint(stage_name: str) -> Path:
    try:
        dependency_map = json.loads(os.environ.get("FPGA_FLOW_DEPENDENCIES_JSON", "{}"))
    except json.JSONDecodeError as exc:
        raise RuntimeError("FPGAFlow supplied invalid dependency metadata") from exc
    stage = dependency_map.get(stage_name)
    if not isinstance(stage, dict) or not isinstance(stage.get("outputs"), dict):
        raise RuntimeError(f"FPGAFlow did not provide successful outputs for {stage_name!r}")
    suffix = "/synth/xc7z020clg400-1/profiles/"
    expected_tail = "embedded_video_ip.dcp"
    candidates: list[Path] = []
    for raw in stage["outputs"]:
        normalized = str(raw).replace("\\", "/")
        if suffix not in normalized or not normalized.endswith(expected_tail):
            continue
        candidate = (ROOT / Path(normalized)).resolve(strict=True)
        if candidate.is_file() and candidate.is_relative_to(ROOT.resolve(strict=True)):
            candidates.append(candidate)
    if len(candidates) != 1:
        raise RuntimeError(f"Expected one synthesized checkpoint from {stage_name!r}, found {candidates}")
    return candidates[0]


def write_profile_manifest(policy: dict, path: Path) -> None:
    fields = (
        "id", "name", "clock_prefix", "ref_pin", "ref_clock", "case_value",
        "clkout0_divide_f", "clkout1_divide", "clkout2_divide", "clkout3_divide",
        "ref_period_ns", "serial_period_ns", "serdes_period_ns", "pixel_period_ns", "monitor_period_ns",
    )
    rows = []
    profiles = policy.get("profiles", [])
    expected = ["480p60", "720p60", "1080p30", "1080p60", "sd"]
    if [(item.get("id"), item.get("name")) for item in profiles] != list(enumerate(expected)):
        raise RuntimeError(f"Timing policy must define profiles 0 through 4 in order: {expected}")
    for profile in profiles:
        missing = [key for key in fields if key not in profile]
        if missing:
            raise RuntimeError(f"Profile {profile.get('name')} is missing fields {missing}")
        rows.append("\t".join(str(profile[field]) for field in fields))
    path.write_text("\n".join(rows) + "\n", encoding="utf-8")


def write_route_detour_manifest(hold_policy: dict, path: Path, profile: str) -> None:
    target_whs = Decimal(str(hold_policy.get("route_detour_target_whs_ns", "0")))
    fallback_method = str(hold_policy.get("route_detour_fallback_method", "none"))
    fallback_min_delay = Decimal(str(hold_policy.get("route_detour_fallback_min_delay_ns", "0")))
    detours = (hold_policy.get("ycbcr_route_detours", [])
               if "ycbcr" in profile.lower() else hold_policy.get("route_detours", []))
    if target_whs <= 0 or not isinstance(detours, list) or not detours:
        raise RuntimeError("Hold policy must declare a positive route-detour target and endpoint set")
    if fallback_method not in {"none", "standard_hold_fix"}:
        raise RuntimeError(f"Unsupported route-detour fallback method: {fallback_method}")
    if fallback_method == "standard_hold_fix" and fallback_min_delay <= target_whs:
        raise RuntimeError("Path-specific hold-fix pressure must exceed the route-detour WHS target")
    fields = ("name", "from_pin", "route_pin", "to_pin", "min_delay_ps", "max_delay_ps")
    seen_names: set[str] = set()
    seen_pairs: set[tuple[str, str]] = set()
    rows = ["name\tfrom_pin\troute_pin\tto_pin\tmin_delay_ps\tmax_delay_ps\ttarget_whs_ns\tfallback_method\tfallback_min_delay_ns"]
    for detour in detours:
        missing = [field for field in fields if field not in detour]
        if missing:
            raise RuntimeError(f"Route-detour entry is missing fields: {missing}")
        name = str(detour["name"])
        from_pin = str(detour["from_pin"])
        route_pin = str(detour["route_pin"])
        to_pin = str(detour["to_pin"])
        min_delay_ps = int(detour["min_delay_ps"])
        max_delay_ps = int(detour["max_delay_ps"])
        pair = (from_pin, to_pin)
        if not name or name in seen_names or pair in seen_pairs:
            raise RuntimeError(f"Duplicate route-detour identity or path pair: {name} {pair}")
        if not from_pin or not route_pin or not to_pin or min_delay_ps <= 0 or max_delay_ps <= min_delay_ps:
            raise RuntimeError(f"Invalid route-detour route-delay bounds: {name}")
        seen_names.add(name)
        seen_pairs.add(pair)
        rows.append(
            "\t".join((
                name, from_pin, route_pin, to_pin, str(min_delay_ps), str(max_delay_ps),
                str(target_whs), fallback_method, str(fallback_min_delay),
            ))
        )
    path.write_text("\n".join(rows) + "\n", encoding="utf-8")


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def read_key_values(path: Path) -> dict[str, str]:
    values: dict[str, str] = {}
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        if "=" in line:
            key, value = line.split("=", 1)
            values[key.strip()] = value.strip()
    return values


def run_vivado_script(
    vivado: Path,
    script: Path,
    arguments: list[str],
    workdir: Path,
    log_path: Path,
    success_marker: str,
) -> str:
    command = [str(vivado), "-mode", "batch", "-source", str(script), "-tclargs", *arguments]
    with log_path.open("w", encoding="utf-8") as log:
        result = subprocess.run(command, cwd=workdir, stdout=log, stderr=subprocess.STDOUT, check=False)
    log_text = log_path.read_text(encoding="utf-8", errors="replace")
    if result.returncode != 0 or success_marker not in log_text:
        tail = "\n".join(log_text.splitlines()[-100:])
        raise RuntimeError(
            f"Vivado step {script.name} failed (exit={result.returncode}, "
            f"marker={success_marker!r}):\n{tail}"
        )
    return log_text


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--synthesis-stage", required=True)
    parser.add_argument("--profile", default="composite_audio_on")
    args = parser.parse_args()

    policy_path = ROOT / "contracts/timing_gate_policy.toml"
    policy = tomllib.loads(policy_path.read_text(encoding="utf-8"))
    hold_policy = policy.get("hold_fix")
    if not isinstance(hold_policy, dict):
        raise RuntimeError("Timing policy is missing the routed hold-fix policy")
    required_hold_fields = (
        "candidate_slack_limit_ns", "collection_scope", "target_whs_ns", "target_guardband_ns",
        "ycbcr_candidate_slack_limit_ns", "ycbcr_target_whs_ns", "ycbcr_target_guardband_ns",
        "collection_limit", "max_refinement_passes", "max_profile_sweeps", "max_lut_delta",
        "max_bram_tile_delta", "directive", "stagnation_sweeps", "route_detour_target_whs_ns", "route_detours",
        "route_detour_fallback_method", "route_detour_fallback_min_delay_ns",
    )
    missing_hold_fields = [field for field in required_hold_fields if field not in hold_policy]
    if missing_hold_fields:
        raise RuntimeError(f"Hold-fix policy is missing fields: {missing_hold_fields}")
    if float(hold_policy["target_whs_ns"]) < float(policy["timing"]["hold_whs_min_ns"]):
        raise RuntimeError("Hold-fix target_whs_ns must be at least the final timing-gate WHS floor")
    if hold_policy["collection_scope"] != "per_static_profile":
        raise RuntimeError("Hold repair must collect paths under each static signoff profile")
    required_profile_margin = (
        Decimal(str(hold_policy["target_whs_ns"]))
        + Decimal(str(hold_policy["target_guardband_ns"]))
    )
    if Decimal(str(hold_policy["candidate_slack_limit_ns"])) < required_profile_margin:
        raise RuntimeError(
            "candidate_slack_limit_ns must cover target_whs_ns plus target_guardband_ns"
        )
    ycbcr_target = Decimal(str(hold_policy["ycbcr_target_whs_ns"]))
    ycbcr_guard = Decimal(str(hold_policy["ycbcr_target_guardband_ns"]))
    ycbcr_candidate = Decimal(str(hold_policy["ycbcr_candidate_slack_limit_ns"]))
    if ycbcr_target < Decimal(str(policy["timing"]["hold_whs_min_ns"])):
        raise RuntimeError("YCbCr hold target must meet the signed global WHS floor")
    if ycbcr_candidate < ycbcr_target + ycbcr_guard:
        raise RuntimeError("YCbCr candidate limit must cover target WHS plus guardband")
    if int(hold_policy["max_profile_sweeps"]) < 1:
        raise RuntimeError("max_profile_sweeps must be positive")
    if int(hold_policy["stagnation_sweeps"]) < 1:
        raise RuntimeError("stagnation_sweeps must be positive")
    if Decimal(str(hold_policy["route_detour_target_whs_ns"])) <= Decimal(str(policy["timing"]["hold_whs_min_ns"])):
        raise RuntimeError("Route-detour target must exceed the signed global WHS floor")
    synthesis_dcp = dependency_checkpoint(args.synthesis_stage)
    output_root = Path(os.environ.get("FPGA_FLOW_OUTPUT_DIR", ROOT / "build/fpga-flow")).resolve()
    timing_root = output_root / "timing" / str(policy["part"]) / "profiles" / args.profile
    timing_root.mkdir(parents=True, exist_ok=True)
    manifest_path = timing_root / "profile_manifest.tsv"
    write_profile_manifest(policy, manifest_path)
    route_detour_manifest = timing_root / "hold_route_detours.tsv"
    write_route_detour_manifest(hold_policy, route_detour_manifest, args.profile)

    model_script = ROOT / "tools/rgb_quantization_model.py"
    model = subprocess.run(
        [sys.executable, str(model_script)], cwd=ROOT, check=True,
        capture_output=True, text=True,
    )
    model_proof_path = timing_root / "rgb_quantization_model.json"
    model_proof_path.write_text(model.stdout, encoding="utf-8")

    phase_model_script = ROOT / "tools/phase_credit_model.py"
    phase_model = subprocess.run(
        [sys.executable, str(phase_model_script)], cwd=ROOT, check=True,
        capture_output=True, text=True,
    )
    phase_model_proof_path = timing_root / "phase_credit_model.json"
    phase_model_proof_path.write_text(phase_model.stdout, encoding="utf-8")

    timing_model_script = ROOT / "tools/timing_class_model.py"
    timing_model_reference = ROOT / "contracts/timing_model_reference.json"
    timing_model = subprocess.run(
        [sys.executable, str(timing_model_script), "--policy", str(policy_path),
         "--reference", str(timing_model_reference), "--project-root", str(ROOT)],
        cwd=ROOT, check=True, capture_output=True, text=True,
    )
    timing_model_proof_path = timing_root / "timing_class_model.json"
    timing_model_proof_path.write_text(timing_model.stdout, encoding="utf-8")

    vivado = Path("/tools/AMDDesignTools/2025.2.1/Vivado/bin/vivado")
    if not vivado.is_file():
        resolved = shutil.which("vivado")
        if resolved is None:
            raise RuntimeError("Vivado 2025.2.1 was not found on the timing host")
        vivado = Path(resolved)

    route_script = ROOT / "tools/route_composite.tcl"
    checkpoint = timing_root / "routed_1080p60.dcp"
    runtime_xdc = timing_root / "runtime_multi_mode_constraints.xdc"
    route_static_xdc = timing_root / "route_1080p60_static.xdc"
    run_vivado_script(
        vivado, route_script,
        ["route", str(ROOT), str(synthesis_dcp), str(timing_root), str(manifest_path), str(policy_path)],
        timing_root, timing_root / "vivado_route.log", "EMBEDDED_VIDEO_IP_TIMING_BASELINE_ROUTE_PASS",
    )
    if not checkpoint.is_file() or not runtime_xdc.is_file() or not route_static_xdc.is_file():
        raise RuntimeError("Baseline route did not produce its DCP and timing constraints")

    profile_rows = list(policy["profiles"])
    profile_names = [str(row["name"]) for row in profile_rows]
    route_profile = str(policy["route_profile"])
    if route_profile not in profile_names:
        raise RuntimeError(f"Canonical route profile {route_profile!r} is missing")
    profile_is_ycbcr = "ycbcr" in args.profile.lower()
    hold_directive = str(hold_policy["ycbcr_directive"] if profile_is_ycbcr else hold_policy["directive"])
    profile_candidate_limit = (hold_policy["ycbcr_candidate_slack_limit_ns"] if profile_is_ycbcr else hold_policy["candidate_slack_limit_ns"])
    profile_target_whs = (hold_policy["ycbcr_target_whs_ns"] if profile_is_ycbcr else hold_policy["target_whs_ns"])
    profile_target_guardband = (hold_policy["ycbcr_target_guardband_ns"] if profile_is_ycbcr else hold_policy["target_guardband_ns"])
    if hold_directive not in {"ExploreWithHoldFix", "ExploreWithAggressiveHoldFix", "standard_hold_fix", "timing_driven_route"}:
        raise RuntimeError(f"Unsupported hold-fix strategy: {hold_directive}")
    profile_root = timing_root / "hold_profiles"
    if profile_root.exists():
        raise RuntimeError(f"Refusing to mix hold evidence from another run: {profile_root}")
    sweep_log = timing_root / "hold_profile_sweeps.tsv"
    sweep_log.write_text(
        "record_type\tsweep\tprofile\tcandidate_path_count\tremaining_target_violations\thold_whs_ns\tsource_checkpoint_sha256\n",
        encoding="utf-8",
    )
    max_profile_sweeps = int(hold_policy["max_profile_sweeps"])
    stagnation_limit = int(hold_policy["stagnation_sweeps"])
    profile_sweeps_run = 0
    final_profile_candidate_count = -1
    converged = False
    stagnant_sweeps = 0
    previous_signature: tuple[int, float] | None = None
    for sweep in range(1, max_profile_sweeps + 1):
        profile_sweeps_run = sweep
        for profile_name in profile_names:
            profile_dir = profile_root / profile_name
            sweep_dir = profile_dir / "sweeps" / f"sweep_{sweep:02d}"
            sweep_dir.mkdir(parents=True, exist_ok=True)
            run_vivado_script(
                vivado,
                route_script,
                [
                    "hold-pass", str(ROOT), str(checkpoint), str(timing_root), str(runtime_xdc), str(manifest_path),
                    profile_name, str(sweep), str(sweep_dir),
                    str(profile_candidate_limit), str(profile_target_whs),
                    str(profile_target_guardband), str(hold_policy["collection_limit"]),
                    hold_directive, str(hold_policy["max_refinement_passes"]),
                ],
                timing_root,
                sweep_dir / "vivado_hold.log",
                "EVIP_HOLD_PROFILE_PASS",
            )
            audit = read_key_values(profile_dir / "hold_audit.tsv")
            with sweep_log.open("a", encoding="utf-8") as stream:
                stream.write(
                    "repair\t{}\t{}\t{}\t{}\tnone\t{}\n".format(
                        sweep, profile_name, audit["candidate_path_count"],
                        audit["remaining_target_violations"], audit["routed_checkpoint_sha256"],
                    )
                )

        verify_log = timing_root / f"vivado_hold_verify_sweep_{sweep:02d}.log"
        run_vivado_script(
            vivado,
            route_script,
            [
                "hold-verify", str(ROOT), str(checkpoint), str(timing_root), str(runtime_xdc), str(manifest_path),
                str(route_static_xdc), str(hold_policy["candidate_slack_limit_ns"]),
                str(hold_policy["target_whs_ns"]), str(hold_policy["target_guardband_ns"]),
                    str(hold_policy["collection_limit"]), str(sweep), str(route_detour_manifest),
            ],
            timing_root,
            verify_log,
            "EVIP_HOLD_PROFILE_VERIFY_RESULT",
        )
        verify_summary = read_key_values(timing_root / "hold_profile_verify_summary.tsv")
        final_profile_candidate_count = int(verify_summary["final_profile_candidate_count"])
        profile_whs = [
            float(read_key_values(profile_root / name / "final_hold_check.tsv")["hold_whs_ns"])
            for name in profile_names
        ]
        current_signature = (final_profile_candidate_count, min(profile_whs))
        print(
            f"EVIP_HOLD_PROFILE_SWEEP_RESULT: sweep={sweep} "
            f"final_candidates={final_profile_candidate_count} "
            f"checkpoint_sha256={verify_summary['final_common_checkpoint_sha256']}"
        )
        if final_profile_candidate_count == 0:
            converged = True
            break
        if previous_signature is not None and (
            current_signature[0] >= previous_signature[0]
            and current_signature[1] <= previous_signature[1] + 0.001
        ):
            stagnant_sweeps += 1
        else:
            stagnant_sweeps = 0
        if stagnant_sweeps >= stagnation_limit:
            print(
                f"EVIP_HOLD_PROFILE_SWEEP_STAGNATED: sweep={sweep} "
                f"candidates={current_signature[0]} worst_whs_ns={current_signature[1]:.6f}"
            )
            break
        previous_signature = current_signature

    route_detour_dir = profile_root / "route_detours"
    route_detour_dir.mkdir(parents=True, exist_ok=True)
    pre_detour_checkpoint = route_detour_dir / "routed_1080p60_before_detours.dcp"
    detoured_checkpoint = route_detour_dir / "routed_1080p60_after_detours.dcp"
    shutil.copy2(checkpoint, pre_detour_checkpoint)
    run_vivado_script(
        vivado,
        route_script,
        ["route-detour", str(ROOT), str(checkpoint), str(route_detour_dir), str(route_static_xdc),
         str(route_detour_manifest), str(detoured_checkpoint)],
        timing_root,
        route_detour_dir / "vivado_route_detours.log",
        "EVIP_HOLD_ROUTE_DETOUR_PASS",
    )
    if not detoured_checkpoint.is_file():
        raise RuntimeError("Pin-specific hold detours did not produce a routed checkpoint")
    shutil.copy2(detoured_checkpoint, checkpoint)

    final_verify_log = timing_root / "vivado_hold_verify_after_route_detours.log"
    run_vivado_script(
        vivado,
        route_script,
        [
            "hold-verify", str(ROOT), str(checkpoint), str(timing_root), str(runtime_xdc), str(manifest_path),
            str(route_static_xdc), str(hold_policy["candidate_slack_limit_ns"]),
            str(hold_policy["target_whs_ns"]), str(hold_policy["target_guardband_ns"]),
            str(hold_policy["collection_limit"]), str(profile_sweeps_run), str(route_detour_manifest),
        ],
        timing_root,
        final_verify_log,
        "EVIP_HOLD_PROFILE_VERIFY_RESULT",
    )
    verify_summary = read_key_values(timing_root / "hold_profile_verify_summary.tsv")
    final_profile_candidate_count = int(verify_summary["final_profile_candidate_count"])
    converged = final_profile_candidate_count == 0
    for profile_name in profile_names:
        check = read_key_values(profile_root / profile_name / "final_hold_check.tsv")
        with sweep_log.open("a", encoding="utf-8") as stream:
            stream.write(
                "final_check\t{}\t{}\t{}\t0\t{}\t{}\n".format(
                    profile_sweeps_run, profile_name, check["candidate_path_count"], check["hold_whs_ns"],
                    check["source_checkpoint_sha256"],
                )
            )

    common_checkpoint_sha256 = sha256(checkpoint)
    (timing_root / "hold_profile_convergence.tsv").write_text("\n".join(
        f"{key}={value}" for key, value in sorted({
            "profile_sweeps_converged": int(converged),
            "profile_sweeps_run": profile_sweeps_run,
            "max_profile_sweeps": max_profile_sweeps,
            "stagnation_sweeps": stagnation_limit,
            "final_profile_check_count": len(profile_names),
            "final_profile_candidate_count": final_profile_candidate_count,
            "candidate_slack_limit_ns": hold_policy["candidate_slack_limit_ns"],
            "route_detour_target_whs_ns": hold_policy["route_detour_target_whs_ns"],
            "route_detour_count": len(hold_policy["route_detours"]),
            "final_common_checkpoint_sha256": common_checkpoint_sha256,
        }.items())
    ) + "\n", encoding="utf-8")
    if converged:
        print(f"EVIP_HOLD_PROFILE_CLOSURE_PASS: sweeps={profile_sweeps_run} checkpoint_sha256={common_checkpoint_sha256}")
    else:
        print(f"EVIP_HOLD_PROFILE_CLOSURE_UNMET: sweeps={profile_sweeps_run} candidates={final_profile_candidate_count}")

    # Maintain the established root-level artifacts while retaining every
    # per-profile/per-sweep report under hold_profiles/.
    route_hold_dir = profile_root / route_profile
    for name in (
        "hold_audit.tsv", "hold_candidates.tsv", "hold_targets.tsv", "original_timing_constraints.xdc",
        "temporary_hold_exceptions.rpt", "valid_exceptions_after_cleanup.xdc", "exceptions_after_cleanup.rpt",
    ):
        shutil.copy2(route_hold_dir / name, timing_root / name)

    run_vivado_script(
        vivado,
        route_script,
        ["signoff", str(ROOT), str(checkpoint), str(timing_root), str(runtime_xdc), str(manifest_path),
         str(policy_path), str(policy["timing"]["metric_path_limit"])],
        timing_root,
        timing_root / "vivado_signoff.log",
        "EMBEDDED_VIDEO_IP_TIMING_SIGNOFF_REPORTS_PASS",
    )

    (timing_root / "checkpoint_identity.json").write_text(json.dumps({
        "synthesis_stage": args.synthesis_stage,
        "profile": args.profile,
        "synthesis_dcp": str(synthesis_dcp),
        "synthesis_dcp_sha256": sha256(synthesis_dcp),
        "routed_dcp_sha256": sha256(checkpoint),
    }, indent=2, sort_keys=True) + "\n", encoding="utf-8")

    validator = ROOT / "tools/validate_composite_timing.py"
    validation = subprocess.run(
        [sys.executable, str(validator), "--policy", str(policy_path),
         "--timing-root", str(timing_root), "--math-proof", str(model_proof_path),
         "--phase-proof", str(phase_model_proof_path),
         "--timing-model-proof", str(timing_model_proof_path)],
        cwd=ROOT, check=False, text=True,
    )
    if validation.returncode != 0:
        raise RuntimeError(f"Composite timing gate failed with exit {validation.returncode}")
    print(f"EMBEDDED_VIDEO_IP_TIMING_GATE_PASS: profile={args.profile} dcp_sha256={sha256(checkpoint)}")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:
        print(f"EMBEDDED_VIDEO_IP_TIMING_FLOW_ERROR: {exc}", file=sys.stderr)
        raise SystemExit(1)
