#!/usr/bin/env python3
"""Gate routed EmbeddedVideoIP timing and static-profile reports."""

from __future__ import annotations

import argparse
import csv
import hashlib
import json
import re
import sys
import tomllib
from pathlib import Path
from typing import Any

from timing_class_model import validate_hold_target_tables


NUMBER = r"[-+]?(?:\d+(?:\.\d*)?|\.\d+)"


def key_values(path: Path) -> dict[str, str]:
    values: dict[str, str] = {}
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        if "=" in line:
            key, value = line.split("=", 1)
            values[key.strip()] = value.strip()
    return values


def hold_utilization(path: Path) -> dict[str, int]:
    content = path.read_text(encoding="utf-8", errors="replace")
    lut = re.search(r"(?mi)^\|\s*Slice LUTs\s*\|\s*([\d,]+)", content)
    bram = re.search(r"(?mi)^\|\s*Block RAM Tile\s*\|\s*([\d,]+)", content)
    if lut is None or bram is None:
        raise ValueError(f"{path}: missing LUT or block-RAM utilization row")
    return {
        "slice_luts": int(lut.group(1).replace(",", "")),
        "block_ram_tiles": int(bram.group(1).replace(",", "")),
    }


def route_detour_specs(hold_policy: dict[str, Any], profile_name: str) -> dict[str, Any]:
    key = "ycbcr_route_detours" if "ycbcr" in profile_name.lower() else "route_detours"
    return {str(row["name"]): row for row in hold_policy.get(key, [])}


def route_detour_apply_gate(timing_root: Path, hold_policy: dict[str, Any]) -> dict[str, Any]:
    expected = route_detour_specs(hold_policy, timing_root.name)
    detour_root = timing_root / "hold_profiles" / "route_detours"
    manifest_path = timing_root / "hold_route_detours.tsv"
    route_profile_xdc = timing_root / "route_1080p60_static.xdc"
    apply_path = detour_root / "route_detour_apply.tsv"
    checkpoint_record_path = detour_root / "route_detour_checkpoint.tsv"
    before_checkpoint = detour_root / "routed_1080p60_before_detours.dcp"
    after_checkpoint = detour_root / "routed_1080p60_after_detours.dcp"
    apply_rows = (
        list(csv.DictReader(apply_path.open(encoding="utf-8"), delimiter="\t"))
        if apply_path.is_file() else []
    )
    actual = {row.get("name", ""): row for row in apply_rows}
    target_whs = float(hold_policy.get("route_detour_target_whs_ns", 0.0))
    exact_endpoint_map = set(actual) == set(expected) and len(actual) == len(apply_rows)
    matching_policy = exact_endpoint_map
    every_path_improved = exact_endpoint_map
    route_profile_meets_target = exact_endpoint_map
    fallback_constraints_closed = exact_endpoint_map
    for name, spec in expected.items():
        row = actual.get(name, {})
        matching_policy &= (
            row.get("from_pin") == spec.get("from_pin")
            and row.get("route_pin") == spec.get("route_pin")
            and row.get("to_pin") == spec.get("to_pin")
            and row.get("min_delay_ps") == str(spec.get("min_delay_ps"))
            and row.get("max_delay_ps") == str(spec.get("max_delay_ps"))
            and row.get("fallback_method") == str(hold_policy.get("route_detour_fallback_method", "none"))
            and abs(float(row.get("fallback_min_delay_ns", "nan")) - float(hold_policy.get("route_detour_fallback_min_delay_ns", 0.0))) <= 1e-6
            and abs(float(row.get("target_whs_ns", "nan")) - target_whs) <= 1e-6
        )
        try:
            before_slack = float(row.get("before_slack_ns", "nan"))
            after_slack = float(row.get("after_slack_ns", "nan"))
        except ValueError:
            before_slack = after_slack = float("nan")
        every_path_improved &= (
            row.get("status") in {"route_detour", "standard_hold_fix", "unresolved"}
            and (after_slack > before_slack or after_slack >= target_whs)
        )
        route_profile_meets_target &= after_slack >= target_whs
        if row.get("fallback_method") == "standard_hold_fix" and row.get("status") == "standard_hold_fix":
            try:
                fallback_before = float(row.get("fallback_constraint_before_ns", "nan"))
                fallback_after = float(row.get("fallback_constraint_after_ns", "nan"))
            except ValueError:
                fallback_before = fallback_after = float("nan")
            fallback_constraints_closed &= fallback_before < 0.0 and fallback_after >= 0.0
        else:
            fallback_constraints_closed &= (
                row.get("fallback_constraint_before_ns") == "none"
                and row.get("fallback_constraint_after_ns") == "none"
            )

    checkpoint_record = key_values(checkpoint_record_path) if checkpoint_record_path.is_file() else {}
    before_sha = hashlib.sha256(before_checkpoint.read_bytes()).hexdigest() if before_checkpoint.is_file() else ""
    after_sha = hashlib.sha256(after_checkpoint.read_bytes()).hexdigest() if after_checkpoint.is_file() else ""
    manifest_sha = hashlib.sha256(manifest_path.read_bytes()).hexdigest() if manifest_path.is_file() else ""
    route_profile_xdc_sha = (
        hashlib.sha256(route_profile_xdc.read_bytes()).hexdigest() if route_profile_xdc.is_file() else ""
    )
    checkpoint_checks = {
        "before_checkpoint_hash_matches": bool(before_sha) and checkpoint_record.get("source_checkpoint_sha256") == before_sha,
        "detoured_checkpoint_hash_matches": bool(after_sha) and checkpoint_record.get("detoured_checkpoint_sha256") == after_sha,
        "detour_manifest_hash_matches": bool(manifest_sha) and checkpoint_record.get("route_detour_manifest_sha256") == manifest_sha,
        "route_profile_xdc_hash_matches": (
            bool(route_profile_xdc_sha)
            and checkpoint_record.get("route_profile_xdc_sha256") == route_profile_xdc_sha
        ),
        "detour_checkpoint_count_matches": (
            checkpoint_record.get("route_detour_count") == str(len(expected))
        ),
    }
    checks = {
        "route_detour_manifest_present": manifest_path.is_file(),
        "route_detour_apply_record_present": apply_path.is_file(),
        "route_detour_endpoint_set_matches_policy": exact_endpoint_map,
        "route_detour_values_match_policy": matching_policy,
        "every_route_detour_improved_or_met_margin": every_path_improved,
        "route_profile_detours_meet_target": route_profile_meets_target,
        "standard_hold_fallback_constraints_closed": fallback_constraints_closed,
        **checkpoint_checks,
    }
    return {
        "passed": all(checks.values()),
        "checks": checks,
        "target_whs_ns": target_whs,
        "apply_rows": apply_rows,
        "checkpoint_identity": {
            "before_sha256": before_sha,
            "after_sha256": after_sha,
            "manifest_sha256": manifest_sha,
            "route_profile_xdc_sha256": route_profile_xdc_sha,
        },
    }


def hold_repair_gate(
    timing_root: Path,
    policy: dict[str, Any],
    profiles: dict[str, Any],
) -> dict[str, Any]:
    hold_policy = dict(policy["hold_fix"])
    if "ycbcr" in timing_root.name.lower():
        hold_policy["candidate_slack_limit_ns"] = hold_policy["ycbcr_candidate_slack_limit_ns"]
        hold_policy["target_whs_ns"] = hold_policy["ycbcr_target_whs_ns"]
        hold_policy["target_guardband_ns"] = hold_policy["ycbcr_target_guardband_ns"]
    validation_policy = dict(policy)
    validation_policy["hold_fix"] = hold_policy
    route_detour_target = float(hold_policy["route_detour_target_whs_ns"])
    expected_route_detours = route_detour_specs(hold_policy, timing_root.name)
    before = hold_utilization(timing_root / "hold_util_before.rpt")
    after = hold_utilization(timing_root / "hold_util_after.rpt")
    lut_delta = after["slice_luts"] - before["slice_luts"]
    bram_delta = after["block_ram_tiles"] - before["block_ram_tiles"]
    candidate_limit = float(hold_policy["candidate_slack_limit_ns"])
    required_margin = float(hold_policy["target_whs_ns"]) + float(hold_policy["target_guardband_ns"])
    if candidate_limit < required_margin:
        raise ValueError("hold candidate limit does not cover target WHS plus guardband")

    checkpoint_identity = json.loads((timing_root / "checkpoint_identity.json").read_text(encoding="utf-8"))
    checkpoint_path = timing_root / "routed_1080p60.dcp"
    checkpoint_sha256 = hashlib.sha256(checkpoint_path.read_bytes()).hexdigest()
    identity_sha_matches = checkpoint_identity.get("routed_dcp_sha256") == checkpoint_sha256

    profile_root = timing_root / "hold_profiles"
    expected_profile_names = set(profiles)
    actual_profile_names = (
        {path.name for path in profile_root.iterdir() if path.is_dir() and path.name in expected_profile_names}
        if profile_root.is_dir() else set()
    )
    convergence = key_values(timing_root / "hold_profile_convergence.tsv")
    try:
        sweep_rows = list(csv.DictReader((timing_root / "hold_profile_sweeps.tsv").open(encoding="utf-8"), delimiter="\t"))
    except FileNotFoundError:
        sweep_rows = []
    profile_sweeps_run = int(convergence.get("profile_sweeps_run", "0"))
    profile_audits: dict[str, Any] = {}
    profile_checks: dict[str, Any] = {}
    final_whs: dict[str, float] = {}
    final_candidate_counts: dict[str, int] = {}
    for name in sorted(expected_profile_names):
        profile_dir = profile_root / name
        audit = key_values(profile_dir / "hold_audit.tsv")
        candidate_count = int(audit.get("candidate_path_count", "-1"))
        target_count = int(audit.get("unique_target_count", "-1"))
        applied_count = int(audit.get("applied_constraint_count", "-1"))
        reported_count = int(audit.get("temporary_constraints_reported", "-1"))
        remaining_count = int(audit.get("temporary_constraints_remaining", "-1"))
        segmented_count = int(audit.get("path_segmentation_count", "-1"))
        cleanup_count = int(audit.get("cleanup_timed_path_count", "-1"))
        refinement_passes = int(audit.get("aggressive_hold_refinement_passes", "-1"))
        remaining_target_violations = int(audit.get("remaining_target_violations", "-1"))
        target_math = validate_hold_target_tables(
            profile_dir / "hold_candidates.tsv",
            profile_dir / "hold_targets.tsv",
            audit,
            validation_policy,
        )

        final_check = key_values(profile_dir / "final_hold_check.tsv")
        final_whs[name] = float(final_check.get("hold_whs_ns", "nan"))
        final_candidate_counts[name] = int(final_check.get("candidate_path_count", "-1"))
        final_candidate_rows = list(
            csv.DictReader((profile_dir / "final_hold_candidates.tsv").open(encoding="utf-8"), delimiter="\t")
        )
        route_detour_path = profile_dir / "route_detour_metrics.tsv"
        route_detour_rows = (
            list(csv.DictReader(route_detour_path.open(encoding="utf-8"), delimiter="\t"))
            if route_detour_path.is_file() else []
        )
        route_detour_by_name = {row.get("name", ""): row for row in route_detour_rows}
        route_detour_metric_names_match = (
            set(route_detour_by_name) == set(expected_route_detours)
            and len(route_detour_by_name) == len(route_detour_rows)
        )
        route_detours_meet_target = route_detour_metric_names_match
        for detour_name, detour_spec in expected_route_detours.items():
            detour_row = route_detour_by_name.get(detour_name, {})
            try:
                detour_slack = float(detour_row.get("worst_slack_ns", "nan"))
                detour_path_count = int(detour_row.get("path_count", "0"))
                detour_target = float(detour_row.get("target_whs_ns", "nan"))
            except ValueError:
                detour_slack = float("nan")
                detour_path_count = 0
                detour_target = float("nan")
            route_detours_meet_target &= (
                detour_row.get("from_pin") == detour_spec.get("from_pin")
                and detour_row.get("route_pin") == detour_spec.get("route_pin")
                and detour_row.get("to_pin") == detour_spec.get("to_pin")
                and detour_row.get("min_delay_ps") == str(detour_spec.get("min_delay_ps"))
                and detour_row.get("max_delay_ps") == str(detour_spec.get("max_delay_ps"))
            and detour_row.get("fallback_method") == str(hold_policy.get("route_detour_fallback_method", "none"))
            and abs(
                float(detour_row.get("fallback_min_delay_ns", "nan"))
                - float(hold_policy.get("route_detour_fallback_min_delay_ns", 0.0))
            ) <= 1e-6
                and detour_path_count > 0
                and bool(detour_row.get("launch_clocks"))
                and bool(detour_row.get("capture_clocks"))
                and abs(detour_target - route_detour_target) <= 1e-6
                and detour_slack >= route_detour_target
            )
        xdc_path = profile_dir / "static_profile.xdc"
        xdc_sha256 = hashlib.sha256(xdc_path.read_bytes()).hexdigest()
        final_xdc_sha_matches = final_check.get("static_profile_xdc_sha256") == xdc_sha256
        original_xdc_path = profile_dir / "original_timing_constraints.xdc"
        original_xdc_sha256 = hashlib.sha256(original_xdc_path.read_bytes()).hexdigest()
        original_xdc_sha_matches = audit.get("original_constraints_sha256") == original_xdc_sha256
        target_history_rows = list(
            csv.DictReader((profile_dir / "final_hold_repair_targets.tsv").open(encoding="utf-8"), delimiter="\t")
        )
        target_history_path = profile_dir / "final_hold_repair_targets.tsv"
        target_history_sha256 = hashlib.sha256(target_history_path.read_bytes()).hexdigest()
        target_history_pairs = {
            (row.get("from_pin", ""), row.get("to_pin", "")) for row in target_history_rows
        }
        expected_sweep_names = [f"sweep_{index:02d}" for index in range(1, profile_sweeps_run + 1)]
        repair_sweep_dirs = [
            profile_dir / "sweeps" / sweep_name for sweep_name in expected_sweep_names
            if (profile_dir / "sweeps" / sweep_name).is_dir()
        ]
        repair_sweep_checks: dict[str, Any] = {}
        expected_repair_targets: dict[tuple[str, str], dict[str, set[str]]] = {}
        for sweep_dir in repair_sweep_dirs:
            sweep_audit = key_values(sweep_dir / "hold_audit.tsv")
            sweep_xdc_path = sweep_dir / "original_timing_constraints.xdc"
            sweep_xdc_sha256 = hashlib.sha256(sweep_xdc_path.read_bytes()).hexdigest()
            sweep_target_math = validate_hold_target_tables(
                sweep_dir / "hold_candidates.tsv",
                sweep_dir / "hold_targets.tsv",
                sweep_audit,
                validation_policy,
            )
            sweep_match = re.fullmatch(r"sweep_(\d+)", sweep_dir.name)
            sweep_number = int(sweep_match.group(1)) if sweep_match else -1
            sweep_records = [
                row for row in sweep_rows
                if row.get("record_type") == "repair"
                and row.get("profile") == name
                and row.get("sweep") == str(sweep_number)
            ]
            sweep_record = sweep_records[0] if len(sweep_records) == 1 else {}
            sweep_targets = list(
                csv.DictReader((sweep_dir / "hold_targets.tsv").open(encoding="utf-8"), delimiter="\t")
            )
            for target_row in sweep_targets:
                pair = (target_row.get("from_pin", ""), target_row.get("to_pin", ""))
                target_record = expected_repair_targets.setdefault(pair, {
                    "sweeps": set(), "launch_clocks": set(), "capture_clocks": set(),
                })
                target_record["sweeps"].add(sweep_dir.name)
                target_record["launch_clocks"].update(filter(None, target_row.get("launch_clocks", "").split(",")))
                target_record["capture_clocks"].update(filter(None, target_row.get("capture_clocks", "").split(",")))
            sweep_target_count = int(sweep_audit.get("unique_target_count", "-1"))
            sweep_applied_count = int(sweep_audit.get("applied_constraint_count", "-1"))
            sweep_reported_count = int(sweep_audit.get("temporary_constraints_reported", "-1"))
            sweep_remaining_constraints = int(sweep_audit.get("temporary_constraints_remaining", "-1"))
            sweep_segmented_count = int(sweep_audit.get("path_segmentation_count", "-1"))
            sweep_cleanup_count = int(sweep_audit.get("cleanup_timed_path_count", "-1"))
            sweep_residual_count = int(sweep_audit.get("remaining_target_violations", "-1"))
            sweep_refinement_count = int(sweep_audit.get("aggressive_hold_refinement_passes", "-1"))
            repair_sweep_checks[sweep_dir.name] = {
                "audit_original_constraints_hash_matches_file": sweep_audit.get("original_constraints_sha256") == sweep_xdc_sha256,
                "repair_record_matches_audit_hash": (
                    len(sweep_records) == 1
                    and sweep_record.get("source_checkpoint_sha256") == sweep_audit.get("routed_checkpoint_sha256")
                ),
                "repair_record_matches_candidate_count": (
                    len(sweep_records) == 1
                    and sweep_record.get("candidate_path_count") == sweep_audit.get("candidate_path_count")
                ),
                "repair_record_matches_residual_count": (
                    len(sweep_records) == 1
                    and sweep_record.get("remaining_target_violations") == sweep_audit.get("remaining_target_violations")
                ),
                "all_sweep_targets_applied_and_reported": sweep_target_count == sweep_applied_count == sweep_reported_count,
                "sweep_temporary_constraints_removed": sweep_remaining_constraints == 0,
                "sweep_paths_remain_timed_and_unsegmented": sweep_cleanup_count == sweep_target_count and sweep_segmented_count == 0,
                "sweep_refinement_count_within_policy": 0 <= sweep_refinement_count <= int(hold_policy["max_refinement_passes"]),
                "sweep_residual_count_recorded": sweep_residual_count >= 0,
                "target_math_closes": sweep_target_math["passed"],
            }
        final_targets_by_pair = {
            (row.get("from_pin", ""), row.get("to_pin", "")): row for row in target_history_rows
        }
        repair_target_union_matches_history = set(final_targets_by_pair) == set(expected_repair_targets)
        if repair_target_union_matches_history:
            for pair, expected_target in expected_repair_targets.items():
                final_target = final_targets_by_pair[pair]
                repair_target_union_matches_history &= (
                    set(filter(None, final_target.get("repair_sweeps", "").split(","))) == expected_target["sweeps"]
                    and set(filter(None, final_target.get("expected_launch_clocks", "").split(","))) == expected_target["launch_clocks"]
                    and set(filter(None, final_target.get("expected_capture_clocks", "").split(","))) == expected_target["capture_clocks"]
                )
        latest_repair_records = [
            row for row in sweep_rows
            if row.get("record_type") == "repair"
            and row.get("profile") == name
            and row.get("sweep") == str(profile_sweeps_run)
        ]
        latest_repair_record = latest_repair_records[0] if len(latest_repair_records) == 1 else {}
        final_repair_target_count = int(final_check.get("repair_target_count", "-1"))
        final_timed_repair_target_count = int(final_check.get("final_timed_repair_target_count", "-1"))
        final_missing_repair_target_count = int(final_check.get("final_missing_repair_target_count", "-1"))
        final_repair_path_segmentation_count = int(final_check.get("final_repair_path_segmentation_count", "-1"))
        final_repair_clock_mismatch_count = int(final_check.get("final_repair_clock_mismatch_count", "-1"))
        profile_result_checks = {
            "profile_repair_files_present": profile_dir.is_dir(),
            "repair_candidate_collection_complete": 0 <= candidate_count < int(hold_policy["collection_limit"]),
            "repair_target_values_match_policy": (
                abs(float(audit.get("target_whs_ns", "nan")) - float(hold_policy["target_whs_ns"])) <= 1e-6
                and abs(float(audit.get("target_guardband_ns", "nan")) - float(hold_policy["target_guardband_ns"])) <= 1e-6
            ),
            "all_repair_targets_applied": target_count == applied_count == reported_count,
            "repair_constraints_restored": audit.get("original_constraints_restored") == "1",
            "repair_constraints_hash_recorded": bool(re.fullmatch(r"[0-9a-f]{64}", audit.get("original_constraints_sha256", ""))),
            "repair_constraints_hash_matches_file": original_xdc_sha_matches,
            "no_temporary_constraints_remain": remaining_count == 0,
            "no_timing_path_segmentation": segmented_count == 0,
            "all_repair_targets_remain_timed": cleanup_count == target_count,
            "repair_refinement_passes_within_policy": 0 <= refinement_passes <= int(hold_policy["max_refinement_passes"]),
            "repair_residual_count_recorded": remaining_target_violations >= 0,
            "repair_candidate_target_math_closes": target_math["passed"],
            "repair_sweep_history_complete": [path.name for path in repair_sweep_dirs] == expected_sweep_names,
            "all_repair_sweep_audits_close": all(
                all(sweep_check.values()) for sweep_check in repair_sweep_checks.values()
            ),
            "final_repair_target_union_matches_history": repair_target_union_matches_history,
            "latest_repair_record_matches_audit": (
                len(latest_repair_records) == 1
                and latest_repair_record.get("source_checkpoint_sha256") == audit.get("routed_checkpoint_sha256")
                and latest_repair_record.get("candidate_path_count") == audit.get("candidate_path_count")
            ),
            "final_check_uses_common_checkpoint": final_check.get("source_checkpoint_sha256") == checkpoint_sha256,
            "final_check_profile_matches_directory": final_check.get("profile_name") == name,
            "final_check_has_complete_path_collection": final_check.get("candidate_collection_complete") == "1",
            "final_check_candidate_table_matches_count": len(final_candidate_rows) == final_candidate_counts[name],
            "final_repair_target_table_matches_count": len(target_history_rows) == final_repair_target_count,
            "final_repair_target_table_hash_matches": final_check.get("final_repair_target_table_sha256") == target_history_sha256,
            "final_repair_target_table_is_unique_and_timed": (
                len(target_history_pairs) == len(target_history_rows)
                and all(int(row.get("timed_path_count", "0")) > 0 for row in target_history_rows)
                and all(int(row.get("segmented_path_count", "-1")) == 0 for row in target_history_rows)
                and all(int(row.get("clock_mismatch_path_count", "-1")) == 0 for row in target_history_rows)
            ),
            "final_repair_target_table_is_timed_and_unsegmented": (
                final_check.get("final_repair_targets_timed") == "1"
                and final_check.get("final_repair_target_collection_complete") == "1"
                and final_timed_repair_target_count == final_repair_target_count
                and final_missing_repair_target_count == 0
                and final_repair_path_segmentation_count == 0
                and final_repair_clock_mismatch_count == 0
            ),
            "final_check_has_no_paths_below_candidate_limit": final_candidate_counts[name] == 0,
            "final_check_meets_candidate_margin": final_whs[name] >= candidate_limit,
            "route_detour_metrics_present_and_unique": route_detour_metric_names_match,
            "all_route_detour_paths_exceed_margin_target": route_detours_meet_target,
            "final_check_has_no_temporary_min_delay": final_check.get("temporary_set_min_delay_count") == "0",
            "final_check_xdc_hash_matches": final_xdc_sha_matches,
        }
        profile_checks[name] = profile_result_checks
        profile_audits[name] = {
            "checks": profile_result_checks,
            "repair_candidate_path_count": candidate_count,
            "repair_unique_target_count": target_count,
            "repair_residual_target_violations": remaining_target_violations,
            "repair_target_math": target_math,
            "repair_sweep_checks": repair_sweep_checks,
            "repair_sweep_count": len(repair_sweep_dirs),
            "final_repair_target_count": final_repair_target_count,
            "final_timed_repair_target_count": final_timed_repair_target_count,
            "final_hold_whs_ns": final_whs[name],
            "final_candidate_path_count": final_candidate_counts[name],
            "route_detour_metrics": route_detour_rows,
            "final_source_checkpoint_sha256": final_check.get("source_checkpoint_sha256"),
            "final_static_xdc_sha256": final_check.get("static_profile_xdc_sha256"),
        }

    recorded_final_profiles = {
        row.get("profile", "") for row in sweep_rows if row.get("record_type") == "final_check"
        and row.get("sweep") == convergence.get("profile_sweeps_run")
    }
    converged = convergence.get("profile_sweeps_converged") == "1"
    convergence_checks = {
        "profile_directory_set_matches_signoff_profiles": actual_profile_names == expected_profile_names,
        "all_profiles_have_final_checks": set(final_candidate_counts) == expected_profile_names,
        "final_check_rows_match_signoff_profiles": recorded_final_profiles == expected_profile_names,
        "bounded_profile_sweeps_converged": (
            converged
            and 1 <= int(convergence.get("profile_sweeps_run", "0")) <= int(hold_policy["max_profile_sweeps"])
        ),
        "convergence_candidate_count_is_zero": int(convergence.get("final_profile_candidate_count", "-1")) == 0,
        "convergence_profile_count_matches": int(convergence.get("final_profile_check_count", "-1")) == len(expected_profile_names),
        "convergence_checkpoint_matches_identity": convergence.get("final_common_checkpoint_sha256") == checkpoint_sha256,
        "checkpoint_identity_matches_dcp": identity_sha_matches,
        "final_profile_checks_share_checkpoint_identity": all(
            profile_audits[name]["final_source_checkpoint_sha256"] == checkpoint_sha256
            for name in expected_profile_names if name in profile_audits
        ),
        "final_profile_checks_report_zero_candidates": all(value == 0 for value in final_candidate_counts.values()),
        "all_final_profiles_meet_project_hold_floor": all(
            float(result["checks"]["timing_summary"]["whs_ns"]) >= float(policy["timing"]["hold_whs_min_ns"])
            for result in profiles.values()
        ),
        "all_final_profiles_strictly_exceed_project_hold_floor": all(
            float(result["checks"]["timing_summary"]["whs_ns"]) > float(policy["timing"]["hold_whs_min_ns"])
            for result in profiles.values()
        ),
    }
    final_whs = {
        name: float(result["checks"]["timing_summary"]["whs_ns"])
        for name, result in profiles.items()
    }
    route_detour_apply = route_detour_apply_gate(timing_root, hold_policy)
    checks = {
        "per_profile_repair_and_final_checks": all(
            all(result.values()) for result in profile_checks.values()
        ),
        "final_common_checkpoint_profile_sweep_closed": all(convergence_checks.values()),
        "lut_resource_budget": lut_delta <= int(hold_policy["max_lut_delta"]),
        "bram_resource_budget": bram_delta <= int(hold_policy["max_bram_tile_delta"]),
        "route_detour_application_audited": route_detour_apply["passed"],
        "route_detours_meet_margin_in_all_profiles": all(
            result.get("all_route_detour_paths_exceed_margin_target", False)
            for result in profile_checks.values()
        ),
    }
    return {
        "passed": all(checks.values()),
        "checks": checks,
        "profile_checks": profile_audits,
        "convergence_checks": convergence_checks,
        "profile_sweeps": convergence,
        "profile_sweep_record_count": len(sweep_rows),
        "final_profile_whs_ns": final_whs,
        "final_candidate_path_counts": final_candidate_counts,
        "checkpoint_identity_sha256": checkpoint_sha256,
        "baseline_slice_luts": before["slice_luts"],
        "final_slice_luts": after["slice_luts"],
        "slice_lut_delta": lut_delta,
        "baseline_block_ram_tiles": before["block_ram_tiles"],
        "final_block_ram_tiles": after["block_ram_tiles"],
        "block_ram_tile_delta": bram_delta,
        "candidate_slack_limit_ns": candidate_limit,
        "required_candidate_margin_ns": required_margin,
        "route_detour_application": route_detour_apply,
        "route_detour_target_whs_ns": route_detour_target,
    }


def timing_metrics(path: Path) -> dict[str, float]:
    text = path.read_text(encoding="utf-8", errors="replace")
    start = text.find("Design Timing Summary")
    if start < 0:
        raise ValueError(f"{path}: missing Design Timing Summary")
    pattern = re.compile(
        rf"(?m)^\s*({NUMBER})\s+({NUMBER})\s+\d+\s+\d+\s+"
        rf"({NUMBER})\s+({NUMBER})\s+\d+\s+\d+\s+"
        rf"({NUMBER})\s+({NUMBER})\s+\d+\s+\d+\s*$"
    )
    match = pattern.search(text[start:])
    if match is None:
        raise ValueError(f"{path}: missing min_max WNS/TNS/WHS/THS summary row")
    wns, tns, whs, ths = (float(match.group(index)) for index in (1, 2, 3, 4))
    return {"wns_ns": wns, "tns_ns": tns, "whs_ns": whs, "ths_ns": ths}


def methodology_counts(path: Path) -> dict[str, int]:
    text = path.read_text(encoding="utf-8", errors="replace")
    pattern = re.compile(
        r"(?m)^\|\s*([A-Z][A-Z0-9-]*)\s*\|\s*"
        r"(?:Critical Warning|Warning|Error|Info)\s*\|.*\|\s*([0-9]+)\s*\|$"
    )
    counts = {match.group(1): int(match.group(2)) for match in pattern.finditer(text)}
    if not counts:
        raise ValueError(f"{path}: methodology rule summary is missing")
    return counts


def cdc_counts(path: Path) -> dict[str, dict[str, int]]:
    text = path.read_text(encoding="utf-8", errors="replace")
    pattern = re.compile(r"(?m)^\s*(CDC-[0-9]+)\s+(Critical|Warning|Info)\s+([0-9]+)\b")
    counts: dict[str, dict[str, int]] = {}
    for match in pattern.finditer(text):
        counts.setdefault(match.group(1), {})[match.group(2)] = int(match.group(3))
    if not counts:
        raise ValueError(f"{path}: CDC rule summary is missing")
    return counts


def gray_pointer_paths(path: Path, policy: dict[str, Any]) -> dict[str, Any]:
    text = path.read_text(encoding="utf-8", errors="replace")
    row_pattern = re.compile(
        r"(?m)^\s*\d+\s+CDC-6\s+Warning\s+Multi-bit synchronized with ASYNC_REG property"
        r"\s+2\s+Max Delay Datapath Only\s+(\S+)\s+(\S+)\s*$"
    )
    rows = row_pattern.findall(text)
    read_source = re.compile(str(policy["cdc"]["gray_pointer_read_source_regex"]))
    read_dest = re.compile(str(policy["cdc"]["gray_pointer_read_destination_regex"]))
    write_source = re.compile(str(policy["cdc"]["gray_pointer_write_source_regex"]))
    write_dest = re.compile(str(policy["cdc"]["gray_pointer_write_destination_regex"]))
    read_count = write_count = 0
    unexpected: list[dict[str, str]] = []
    for source, destination in rows:
        if "u_audio_fifo/" not in source and "u_audio_fifo/" not in destination:
            continue
        if source.rsplit("/", 2)[0] != destination.rsplit("/", 2)[0]:
            unexpected.append({"source": source, "destination": destination})
        elif read_source.search(source) and read_dest.search(destination):
            read_count += 1
        elif write_source.search(source) and write_dest.search(destination):
            write_count += 1
        else:
            unexpected.append({"source": source, "destination": destination})
    return {
        "read_gray_paths": read_count,
        "write_gray_paths": write_count,
        "unexpected_fifo_paths": unexpected,
        "synchronized_bus_rows": len(rows),
    }


def bus_skew_sections(path: Path) -> list[dict[str, Any]]:
    content = path.read_text(encoding="utf-8", errors="replace")
    marker = "2. Bus Skew Report Per Constraint"
    if marker not in content:
        raise ValueError(f"{path}: missing per-constraint bus-skew section")
    detail = content.split(marker, 1)[1]
    matches = list(re.finditer(r"(?m)^Id:\s*(\d+)\s*$", detail))
    sections: list[dict[str, Any]] = []
    for index, match in enumerate(matches):
        end = matches[index + 1].start() if index + 1 < len(matches) else len(detail)
        section = detail[match.end():end]
        endpoints = re.search(r"(?m)^Endpoints:\s*(\d+)\s*$", section)
        requirement = re.search(rf"(?m)^Requirement:\s*({NUMBER})ns\s*$", section)
        if endpoints is None or requirement is None:
            raise ValueError(f"{path}: bus-skew constraint {match.group(1)} is incomplete")
        met = [float(value) for value in re.findall(rf"Slack \(MET\)\s*:\s*({NUMBER})ns", section)]
        violated = [float(value) for value in re.findall(rf"Slack \(VIOLATED\)\s*:\s*({NUMBER})ns", section)]
        sections.append({
            "id": int(match.group(1)),
            "text": section,
            "endpoints": int(endpoints.group(1)),
            "requirement_ns": float(requirement.group(1)),
            "met_slacks_ns": met,
            "violated_slacks_ns": violated,
        })
    if not sections:
        raise ValueError(f"{path}: no bus-skew constraints were reported")
    return sections


def bus_skew_gate(path: Path, policy: dict[str, Any]) -> dict[str, Any]:
    sections = bus_skew_sections(path)
    checks: list[dict[str, Any]] = []
    passed = not any(section["violated_slacks_ns"] for section in sections)
    required_ns = float(policy["bus_skew"]["required_skew_ns"])
    for expected in policy["bus_skew"]["required_constraints"]:
        from_pattern = re.compile(str(expected["from_regex"]))
        to_pattern = re.compile(str(expected["to_regex"]))
        matching = [
            section for section in sections
            if from_pattern.search(section["text"]) and to_pattern.search(section["text"])
        ]
        if len(matching) != 1:
            checks.append({"name": expected["name"], "matched_constraints": len(matching), "passed": False})
            passed = False
            continue
        section = matching[0]
        check_passed = (
            abs(section["requirement_ns"] - required_ns) <= 0.001
            and section["endpoints"] >= int(expected["min_endpoints"])
            and len(section["met_slacks_ns"]) >= int(expected["min_met_paths"])
            and all(value >= float(expected.get("min_met_slack_ns", 0.0)) for value in section["met_slacks_ns"])
            and not section["violated_slacks_ns"]
        )
        checks.append({
            "name": expected["name"],
            "constraint_id": section["id"],
            "endpoints": section["endpoints"],
            "requirement_ns": section["requirement_ns"],
            "met_slacks_ns": section["met_slacks_ns"],
            "violated_slacks_ns": section["violated_slacks_ns"],
            "passed": check_passed,
        })
        passed = passed and check_passed
    return {"passed": passed, "constraints": checks}


def drc_errors(path: Path) -> list[dict[str, Any]]:
    content = path.read_text(encoding="utf-8", errors="replace")
    if "Report DRC" not in content or "REPORT SUMMARY" not in content:
        raise ValueError(f"{path}: DRC report summary is missing")
    row_pattern = re.compile(r"(?m)^\|\s*([^|]+?)\s*\|\s*(Error|Critical Warning)\s*\|[^|]*\|\s*(\d+)\s*\|")
    errors = []
    for match in row_pattern.finditer(content):
        if match.group(2) == "Error" and int(match.group(3)) > 0:
            errors.append({"rule": match.group(1).strip(), "count": int(match.group(3))})
    return errors


def pulse_rows(path: Path) -> list[dict[str, Any]]:
    content = path.read_text(encoding="utf-8", errors="replace")
    if "Pulse Width Report" not in content:
        raise ValueError(f"{path}: pulse-width report header is missing")
    pattern = re.compile(
        rf"^\s*(Min Period|Max Period|Low Pulse Width|High Pulse Width|Max Skew)"
        rf"\s+\S+\s+(\S+)\s+\S+\s+({NUMBER})\s+({NUMBER})\s+({NUMBER})"
        rf"\s+\S+\s+(\S+)\s*$"
    )
    rows: list[dict[str, Any]] = []
    clock = ""
    check_prefix = ("Min Period", "Max Period", "Low Pulse Width", "High Pulse Width", "Max Skew")
    for line in content.splitlines():
        if line.strip().startswith("Clock Name:"):
            clock = line.split(":", 1)[1].strip()
            continue
        match = pattern.match(line)
        if match is None:
            if line.lstrip().startswith(check_prefix):
                raise ValueError(f"{path}: malformed pulse row: {line.strip()}")
            continue
        rows.append({
            "clock": clock,
            "check_type": match.group(1),
            "lib_pin": match.group(2),
            "required_ns": float(match.group(3)),
            "actual_ns": float(match.group(4)),
            "slack_ns": float(match.group(5)),
            "endpoint": match.group(6),
        })
    return rows


def pulse_gate(timing_root: Path, policy: dict[str, Any]) -> dict[str, Any]:
    pulse_policy = policy["pulse_width"]
    exceptions = pulse_policy.get("exceptions", [])
    profile_names = {str(profile["name"]) for profile in policy["profiles"]}
    expected_zero_profiles = set(pulse_policy.get("zero_violation_profiles", []))
    invalid: list[dict[str, Any]] = []
    missing_expected: list[dict[str, str]] = []
    matched: list[dict[str, str]] = []
    per_profile: dict[str, Any] = {}
    total_negative_rows = 0

    if not expected_zero_profiles.issubset(profile_names):
        return {
            "passed": False,
            "negative_row_count": 0,
            "matched_endpoints": [],
            "unexpected_negative_rows": [],
            "missing_expected_endpoints": [],
            "per_profile": {},
            "error": "pulse_width.zero_violation_profiles references an unknown timing profile",
        }

    for profile_name in sorted(profile_names):
        report_path = timing_root / "profiles" / profile_name / "pulse_width.rpt"
        negative_rows = [row for row in pulse_rows(report_path) if row["slack_ns"] < 0.0]
        total_negative_rows += len(negative_rows)
        profile_exceptions = [item for item in exceptions if str(item.get("profile")) == profile_name]
        matched_by_exception: dict[int, set[str]] = {
            index: set() for index in range(len(profile_exceptions))
        }
        profile_invalid: list[dict[str, Any]] = []

        for row in negative_rows:
            row_matched = False
            for index, exception in enumerate(profile_exceptions):
                expected_suffixes = set(exception["expected_endpoint_suffixes"])
                suffix = next((item for item in expected_suffixes if row["endpoint"].endswith(item)), None)
                good = (
                    row["clock"] == exception["clock"]
                    and row["check_type"] == exception["check_type"]
                    and row["lib_pin"] == exception["lib_pin"]
                    and suffix is not None
                    and abs(row["slack_ns"] - float(exception["slack_ns"]))
                    <= float(exception["slack_tolerance_ns"])
                    and suffix not in matched_by_exception[index]
                )
                if good:
                    matched_by_exception[index].add(suffix)
                    matched.append({"profile": profile_name, "endpoint": suffix})
                    row_matched = True
                    break
            if not row_matched:
                invalid_row = {"profile": profile_name, **row}
                invalid.append(invalid_row)
                profile_invalid.append(invalid_row)

        profile_missing: list[dict[str, str]] = []
        for index, exception in enumerate(profile_exceptions):
            expected_suffixes = set(exception["expected_endpoint_suffixes"])
            absent = expected_suffixes - matched_by_exception[index]
            for endpoint in sorted(absent):
                item = {"profile": profile_name, "endpoint": endpoint}
                missing_expected.append(item)
                profile_missing.append(item)

        profile_passed = not profile_invalid and not profile_missing
        profile_matched = sorted(
            suffix for endpoint_set in matched_by_exception.values() for suffix in endpoint_set
        )
        per_profile[profile_name] = {
            "passed": profile_passed,
            "negative_row_count": len(negative_rows),
            "matched_endpoints": profile_matched,
            "unexpected_negative_rows": profile_invalid,
            "missing_expected_endpoints": profile_missing,
        }

    classifications = sorted({str(item.get("classification", "")) for item in exceptions if item.get("classification")})
    zero_profiles_clean = all(
        per_profile[name]["negative_row_count"] == 0 for name in expected_zero_profiles
    )
    return {
        "passed": not invalid and not missing_expected and zero_profiles_clean and set(per_profile) == profile_names,
        "classification": classifications,
        "negative_row_count": total_negative_rows,
        "zero_violation_profiles_clean": zero_profiles_clean,
        "matched_endpoints": matched,
        "unexpected_negative_rows": invalid,
        "missing_expected_endpoints": missing_expected,
        "per_profile": per_profile,
        "source": "independent static-profile pulse reports; combined multi-mode pulse report retained as diagnostic only",
    }


def profile_gate(profile: dict[str, Any], profile_dir: Path, policy: dict[str, Any]) -> dict[str, Any]:
    metrics = {key: float(value) for key, value in key_values(profile_dir / "profile_timing_metrics.tsv").items() if key.endswith("_ns")}
    path_values = key_values(profile_dir / "profile_timing_metrics.tsv")
    timing_summary = timing_metrics(profile_dir / "timing_summary.rpt")
    thresholds = policy["timing"]
    timing_checks: dict[str, bool] = {}
    for domain in ("all", "video"):
        for kind, threshold in (("setup_wns", float(thresholds["setup_wns_min_ns"])), ("hold_whs", float(thresholds["hold_whs_min_ns"]))):
            key = f"{domain}_{kind}_ns"
            timing_checks[key] = metrics.get(key, float("-inf")) >= threshold
        for kind, threshold in (("setup_tns", float(thresholds["tns_abs_max_ns"])), ("hold_ths", float(thresholds["ths_abs_max_ns"]))):
            key = f"{domain}_{kind}_ns"
            timing_checks[key] = abs(metrics.get(key, float("inf"))) <= threshold
        for key in (f"{domain}_setup_path_count", f"{domain}_hold_path_count"):
            timing_checks[key] = int(path_values.get(key, "0")) > 0
    summary_crosscheck = {
        "wns_ns": abs(timing_summary["wns_ns"] - metrics.get("all_setup_wns_ns", float("inf"))) <= 0.005,
        "tns_ns": abs(timing_summary["tns_ns"] - metrics.get("all_setup_tns_ns", float("inf"))) <= 0.005,
        "whs_ns": abs(timing_summary["whs_ns"] - metrics.get("all_hold_whs_ns", float("inf"))) <= 0.005,
        "ths_ns": abs(timing_summary["ths_ns"] - metrics.get("all_hold_ths_ns", float("inf"))) <= 0.005,
    }

    clock_map = key_values(profile_dir / "profile_clock_map.tsv")
    period_checks: dict[str, bool] = {}
    for suffix in ("serial", "serdes", "pixel", "monitor"):
        key = f"{suffix}_period_ns"
        actual = float(clock_map.get(key, "nan"))
        expected = float(profile[f"{suffix}_period_ns"])
        period_checks[key] = abs(actual - expected) <= 0.005
    period_checks["one_active_clock_per_output"] = all(clock_map.get(f"{suffix}_clock_name") for suffix in ("serial", "serdes", "pixel", "monitor"))

    methodology = methodology_counts(profile_dir / "methodology.rpt")
    method_checks = {rule: methodology.get(rule, 0) == 0 for rule in policy["methodology"]["profile_zero_warning_rules"]}
    method_checks.update({rule: methodology.get(rule, 0) == int(expected) for rule, expected in policy["methodology"]["profile_expected_warning_counts"].items()})

    cdc = cdc_counts(profile_dir / "cdc.rpt")
    cdc_checks = {
        rule: cdc.get(rule, {}).get("Critical", 0) == 0
        for rule in policy["cdc"]["profile_zero_critical_rules"]
    }
    cdc_checks.update({
        rule: cdc.get(rule, {}).get("Critical", 0) == int(expected)
        for rule, expected in policy["cdc"]["profile_expected_critical_counts"].items()
    })
    cdc_checks["no_critical_cdc"] = all(counts.get("Critical", 0) == 0 for counts in cdc.values())
    gray_paths = gray_pointer_paths(profile_dir / "cdc.rpt", policy)
    cdc_checks["read_and_write_gray_pointer_paths_identified"] = (
        gray_paths["read_gray_paths"] == 1
        and gray_paths["write_gray_paths"] == 1
        and not gray_paths["unexpected_fifo_paths"]
    )

    bus_skew = bus_skew_gate(profile_dir / "bus_skew.rpt", policy)
    errors = drc_errors(profile_dir / "drc.rpt")
    checks = {
        "timing": timing_checks,
        "clock_periods": period_checks,
        "methodology": method_checks,
        "cdc": cdc_checks,
        "bus_skew": bus_skew,
        "drc_errors": errors,
        "timing_summary": timing_summary,
        "timing_summary_crosscheck": summary_crosscheck,
    }
    passed = (
        all(timing_checks.values())
        and all(period_checks.values())
        and all(method_checks.values())
        and all(cdc_checks.values())
        and all(summary_crosscheck.values())
        and bus_skew["passed"]
        and len(errors) <= int(policy["drc"]["errors_max"])
    )
    return {"passed": passed, "checks": checks}


def worst_slacks(profiles: dict[str, Any]) -> dict[str, float]:
    """Report independent minima. Do not assume one mode limits both checks."""
    return {
        f"worst_{metric}": min(row["checks"]["timing_summary"][metric] for row in profiles.values())
        for metric in ("wns_ns", "whs_ns")
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--policy", type=Path, required=True)
    parser.add_argument("--timing-root", type=Path, required=True)
    parser.add_argument("--math-proof", type=Path, required=True)
    parser.add_argument("--phase-proof", type=Path, required=True)
    parser.add_argument("--timing-model-proof", type=Path, required=True)
    args = parser.parse_args()

    policy = tomllib.loads(args.policy.read_text(encoding="utf-8"))
    proof = json.loads(args.math_proof.read_text(encoding="utf-8"))
    if not proof.get("exact_identity") or proof.get("mismatch_count") != 0 or proof.get("input_values_checked") != 256:
        raise ValueError("exhaustive RGB range-conversion math proof is missing or failed")
    phase_proof = json.loads(args.phase_proof.read_text(encoding="utf-8"))
    if not phase_proof.get("exact_equivalence") or phase_proof.get("mismatch_count") != 0:
        raise ValueError("phase-credit comparator equivalence model is missing or failed")
    acr_phase_proof = phase_proof.get("acr_line_phase_model", {})
    if not acr_phase_proof.get("exact_equivalence") or acr_phase_proof.get("mismatch_count") != 0:
        raise ValueError("ACR line-phase threshold equivalence model is missing or failed")
    timing_model = json.loads(args.timing_model_proof.read_text(encoding="utf-8"))
    if not timing_model.get("avi_relocation", {}).get("exact_equivalence") or timing_model.get("avi_relocation", {}).get("mismatch_count") != 0:
        raise ValueError("AVI packet relocation equivalence model is missing or failed")
    if not timing_model.get("hold_margin", {}).get("conditional_identity_proven"):
        raise ValueError("hold min-delay target algebra proof is missing or failed")
    if not timing_model.get("rtl_structure", {}).get("passed"):
        raise ValueError("RTL no longer matches the modeled AVI relocation")
    if not timing_model.get("static_hold_coverage", {}).get("passed"):
        raise ValueError("hold collection policy does not cover static-profile-only paths")
    if not timing_model.get("route_detour_model", {}).get("passed"):
        raise ValueError("pin-specific route-detour model does not cover every measured boundary path class")
    if timing_model.get("hold_margin", {}).get("physical_implementation_premise_proven") is not False:
        raise ValueError("hold model must leave physical optimization closure to measured timing reports")
    if timing_model.get("route_detour_model", {}).get("physical_implementation_premise_proven") is not False:
        raise ValueError("route-detour model must leave physical closure to final Vivado timing reports")

    profiles: dict[str, Any] = {}
    for profile in policy["profiles"]:
        name = str(profile["name"])
        profiles[name] = profile_gate(profile, args.timing_root / "profiles" / name, policy)
    pulse = pulse_gate(args.timing_root, policy)
    hold_fix = hold_repair_gate(args.timing_root, policy, profiles)
    passed = all(result["passed"] for result in profiles.values()) and pulse["passed"] and hold_fix["passed"]
    result = {
        "schema_version": 1,
        "part": policy["part"],
        "vivado_version": policy["vivado_version"],
        "policy_version": policy["policy_version"],
        "route_profile": policy["route_profile"],
        "math_proof": proof,
        "phase_credit_model": phase_proof,
        "timing_class_model": timing_model,
        "hold_fix": hold_fix,
        "profiles": profiles,
        # Expose the most restrictive static profile for each FPGAFlow gate.
        # The full policy, CDC, skew and pulse checks above remain mandatory.
        **worst_slacks(profiles),
        "pulse_width_exception": pulse,
        "passed": passed,
    }
    output_path = args.timing_root / "timing_gate.json"
    output_path.write_text(json.dumps(result, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    print(json.dumps({"passed": passed, "profile_pass": {name: value["passed"] for name, value in profiles.items()}, "pulse_width_pass": pulse["passed"], "hold_fix_pass": hold_fix["passed"], "report": str(output_path)}, sort_keys=True))
    return 0 if passed else 1


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:
        print(f"TIMING_GATE_ERROR: {exc}", file=sys.stderr)
        raise SystemExit(2)
