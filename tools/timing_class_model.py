#!/usr/bin/env python3
"""Exact arithmetic and functional-equivalence model for the timing-class fix.

The model proves two properties independently of placement:

1. Moving color-correct AVI generation into the packet-source snapshot preserves
   the packet payload for every implemented packet type and supported AVI
   configuration. This is a symbolic case split over all payload values.
2. For a fixed hold path and fixed clock relationship, the min-delay target
   computed by hold_margin.tcl is sufficient for a requested WHS plus guardband.

The model deliberately does not predict Vivado's physical optimization result.
That is closed only by the four final static-profile timing reports.
"""

from __future__ import annotations

import argparse
import csv
import json
import re
from decimal import Decimal
from pathlib import Path
from typing import Any


PACKET_HEADER_LOW_BYTES = {
    "audio_sample": 0x02,
    "acr": 0x01,
    "audio_infoframe": 0x84,
    "avi_infoframe": 0x82,
}
SUPPORTED_VICS = (1, 4, 16, 34)


def decimal(value: Any) -> Decimal:
    """Parse decimal text without introducing binary-float rounding."""
    return Decimal(str(value))


def avi_infoframe(vic: int, color_mode: int, colorimetry: int, ycc_range: int) -> tuple[int, tuple[int, ...]]:
    """Bit-exact Python port of hdmi_avi_infoframe.sv's header and payload."""
    if vic not in SUPPORTED_VICS:
        raise ValueError(f"unsupported VIC {vic}")
    if color_mode not in (0, 1) or colorimetry not in (0, 1) or ycc_range not in (0, 1):
        raise ValueError("AVI color parameters are outside the RTL parameter domain")

    header_bytes = (0x82, 0x02, 0x0D)  # HB0, HB1, HB2, low byte first
    payload = [0] * 28
    picture_aspect_code = 0b01 if vic == 1 else 0b10
    if color_mode == 0:
        colorimetry_code = 0
        payload[1] = 0x10
        payload[3] = 0x00
    else:
        colorimetry_code = 0b01 if colorimetry == 0 else 0b10
        payload[1] = 0x50
        payload[5] = 0x00 if ycc_range == 0 else 0x40
    payload[2] = (colorimetry_code << 6) | (picture_aspect_code << 4) | 0b1000
    payload[4] = vic
    checksum = (sum(header_bytes) + sum(payload[1:13])) & 0xFF
    payload[0] = (-checksum) & 0xFF

    header = header_bytes[0] | (header_bytes[1] << 8) | (header_bytes[2] << 16)
    subpackets = tuple(
        sum(payload[start + byte] << (8 * byte) for byte in range(7))
        for start in (0, 7, 14, 21)
    )
    return header, subpackets


def legacy_tx_color_mux(
    source_header: int,
    source_subpackets: tuple[int, int, int, int],
    color_avi: tuple[int, tuple[int, int, int, int]],
) -> tuple[int, tuple[int, int, int, int]]:
    """Model the old top-level HB0 == 0x82 wide mux."""
    if (source_header & 0xFF) == 0x82:
        return color_avi
    return source_header, source_subpackets


def relocated_source_packet(
    kind: str,
    source_header: int,
    source_subpackets: tuple[int, int, int, int],
    color_avi: tuple[int, tuple[int, int, int, int]],
) -> tuple[int, tuple[int, int, int, int]]:
    """Model packet-source generation after AVI parameters move upstream."""
    if kind == "avi_infoframe":
        return color_avi
    return source_header, source_subpackets


def avi_relocation_proof(reference: dict[str, Any]) -> dict[str, Any]:
    vics = tuple(int(value) for value in reference["supported_vics"])
    color_modes = tuple(int(value) for value in reference["avi_color_modes"])
    colorimetry_values = tuple(int(value) for value in reference["avi_colorimetry_values"])
    range_values = tuple(int(value) for value in reference["avi_ycc_range_values"])
    packet_headers = {
        name: int(value, 16)
        for name, value in reference["avi_packet_header_low_bytes"].items()
    }
    if packet_headers != PACKET_HEADER_LOW_BYTES:
        raise ValueError("packet-type header table no longer matches the RTL source modules")
    non_avi = {key: value for key, value in packet_headers.items() if key != "avi_infoframe"}
    if any(value == packet_headers["avi_infoframe"] for value in non_avi.values()):
        raise ValueError("an implemented non-AVI packet collides with the AVI selector")

    configurations = 0
    transaction_cases = 0
    for vic in vics:
        for color_mode in color_modes:
            for colorimetry in colorimetry_values:
                for ycc_range in range_values:
                    configurations += 1
                    old_default_avi = avi_infoframe(vic, 0, 0, 0)
                    color_avi = avi_infoframe(vic, color_mode, colorimetry, ycc_range)
                    kind_tag = {"audio_sample": 0x52, "acr": 0x51, "audio_infoframe": 0x54}
                    payloads = {
                        kind: tuple((tag << 48) | index for index in range(1, 5))
                        for kind, tag in kind_tag.items()
                    }
                    for kind, low_byte in packet_headers.items():
                        transaction_cases += 1
                        if kind == "avi_infoframe":
                            source_header = old_default_avi[0]
                            source_subpackets = old_default_avi[1]
                        else:
                            source_header = low_byte | (0x5A << 8) | (0xA5 << 16)
                            source_subpackets = payloads[kind]
                        old_output = legacy_tx_color_mux(source_header, source_subpackets, color_avi)
                        new_output = relocated_source_packet(kind, source_header, source_subpackets, color_avi)
                        if old_output != new_output:
                            raise AssertionError(f"AVI relocation mismatch: {kind}, VIC {vic}, color {(color_mode, colorimetry, ycc_range)}")

    # This case split is universal over the 224-bit packet payload:
    # AVI selects the identical parameterized generator output in both paths;
    # every other implemented packet has HB0 != 0x82, so both paths pass it through.
    return {
        "exact_equivalence": True,
        "proof_domain": "all payload values by exhaustive packet-type case split",
        "implemented_packet_types": packet_headers,
        "supported_vics": list(vics),
        "color_configuration_count": configurations,
        "transaction_cases_checked": transaction_cases,
        "mismatch_count": 0,
        "handshake_cycle_change": False,
        "reason": "only AVI generator parameters move; selector, snapshot, valid/ready, and serializer state are unchanged",
    }


def hold_target_model(reference: dict[str, Any], policy: dict[str, Any]) -> dict[str, Any]:
    hold = reference["hold"]
    path_delay = decimal(hold["data_delay_ns"])
    path_slack = decimal(hold["slack_ns"])
    default_requirement = path_delay - path_slack
    recorded_requirement = decimal(hold["default_hold_requirement_ns"])
    legacy_target = decimal(hold["legacy_target_whs_ns"])
    legacy_guardband = decimal(hold["legacy_guardband_ns"])
    legacy_min_delay = decimal(hold["legacy_target_min_delay_ns"])
    probe = hold["min_delay_probe"]
    probe_min_delay = decimal(probe["applied_min_delay_ns"])
    probe_constrained_slack = decimal(probe["constrained_slack_ns"])
    new_target = decimal(policy["hold_fix"]["target_whs_ns"])
    new_guardband = decimal(policy["hold_fix"]["target_guardband_ns"])
    gate_floor = decimal(policy["timing"]["hold_whs_min_ns"])
    if new_target != decimal(hold["proposed_target_whs_ns"]):
        raise AssertionError("hold target in policy does not match the modeled design target")
    if new_guardband != decimal(hold["proposed_guardband_ns"]):
        raise AssertionError("hold guardband in policy does not match the modeled guardband")
    if gate_floor != decimal(hold["required_profile_whs_floor_ns"]):
        raise AssertionError("timing gate WHS floor does not match the modeled final-profile floor")
    if default_requirement != recorded_requirement:
        raise AssertionError("default hold requirement inferred from report does not match the reference")

    # The measured Vivado behavior is that set_min_delay M shifts the default
    # hold slack by -M. Therefore M is the requested WHS plus guardband; it is
    # not the absolute C-to-D datapath delay.
    legacy_min_delay_model = default_requirement + legacy_target + legacy_guardband
    if legacy_min_delay_model != legacy_min_delay:
        raise AssertionError(
            f"legacy min-delay value mismatch: computed {legacy_min_delay_model}, recorded {legacy_min_delay}"
        )
    if path_slack - probe_min_delay != probe_constrained_slack:
        raise AssertionError("Vivado min-delay probe does not match the measured slack-shift equation")

    corrected_min_delay = new_target + new_guardband
    corrected_constrained_slack = path_slack - corrected_min_delay
    required_total_data_delay = default_requirement + corrected_min_delay
    required_route_delay = required_total_data_delay - decimal(hold["source_clock_to_q_ns"])
    route_delay_increment = required_route_delay - decimal(hold["routed_net_delay_ns"])
    required_total_data_delay_for_gate = default_requirement + gate_floor
    additional_delay_for_gate = max(Decimal(0), required_total_data_delay_for_gate - path_delay)

    return {
        "conditional_identity_proven": True,
        "identity": "Vivado constrained_hold_slack = default_hold_slack - set_min_delay",
        "default_hold_requirement_ns": str(default_requirement),
        "measured_hold_slack_ns": str(path_slack),
        "measured_probe_min_delay_ns": str(probe_min_delay),
        "measured_probe_constrained_slack_ns": str(probe_constrained_slack),
        "legacy_formula_set_min_delay_ns": str(legacy_min_delay),
        "legacy_formula_overconstraint_ns": str(legacy_min_delay - (legacy_target + legacy_guardband)),
        "gate_floor_ns": str(gate_floor),
        "additional_delay_needed_for_gate_ns": str(additional_delay_for_gate),
        "new_policy_target_whs_ns": str(new_target),
        "new_policy_guardband_ns": str(new_guardband),
        "correct_set_min_delay_ns": str(corrected_min_delay),
        "constrained_slack_before_repair_ns": str(corrected_constrained_slack),
        "required_total_data_delay_ns": str(required_total_data_delay),
        "required_route_delay_ns": str(required_route_delay),
        "additional_route_delay_ns": str(route_delay_increment),
        "new_policy_requested_slack_plus_guardband_ns": str(corrected_min_delay),
        "single_path_aggressive_probe": hold["single_path_aggressive_hold_probe"],
        "max_refinement_passes": int(policy["hold_fix"].get("max_refinement_passes", 0)),
        "physical_implementation_premise_proven": False,
        "physical_implementation_note": "The algebra is exact for a fixed path; final reports must prove the router/phys_opt realized the target.",
        "prior_runtime_candidate_paths": int(hold["prior_runtime_candidate_path_count"]),
        "prior_runtime_deduplicated_targets": int(hold["prior_runtime_unique_target_count"]),
        "prior_runtime_slice_lut_delta": int(hold["prior_runtime_slice_lut_delta"]),
    }


def fanout_model(reference: dict[str, Any]) -> dict[str, Any]:
    setup = reference["setup"]
    loads = (
        sum(int(value) for value in setup["payload_loads_by_subpacket"].values())
        + int(setup["header_state_loads"])
        + int(setup["avi_state_loads"])
    )
    lut_loads = int(setup["header_select_lut5_loads"]) + int(setup["header_select_lut4_loads"])
    net_share = decimal(setup["net_delay_ns"]) / decimal(setup["data_delay_ns"])
    if loads != int(setup["header_select_net_fanout"]) or lut_loads != loads:
        raise AssertionError("measured high-fanout load decomposition does not close")
    if sum(int(value) for value in setup["payload_loads_by_subpacket"].values()) != 156:
        raise AssertionError("three subpacket banks should account for 156 measured mux loads")
    return {
        "measured_fanout": loads,
        "measured_load_decomposition": {
            "subpacket_payload_muxes": sum(int(value) for value in setup["payload_loads_by_subpacket"].values()),
            "header_state_muxes": int(setup["header_state_loads"]),
            "avi_state_control": int(setup["avi_state_loads"]),
            "lut5_count": int(setup["header_select_lut5_loads"]),
            "lut4_count": int(setup["header_select_lut4_loads"]),
        },
        "data_net_delay_fraction": str(net_share),
        "route_delay_dominates": net_share > Decimal("0.80"),
        "after_fix_physical_timing_gain_proven": False,
        "required_measurement": "rerun Vivado post-route and compare WNS/WHS plus the identified net fanout",
    }


def static_hold_coverage_model(reference: dict[str, Any], policy: dict[str, Any]) -> dict[str, Any]:
    current_diagnostic = reference.get("current_hold_diagnostic", {})
    paths = current_diagnostic.get(
        "static_profile_worst_hold_paths", reference["static_profile_worst_hold_paths"]
    )
    profiles = {name: record for name, record in paths.items() if isinstance(record, dict)}
    margins = {name: decimal(record["whs_ns"]) for name, record in profiles.items()}
    required_floor = decimal(policy["timing"]["hold_whs_min_ns"])
    hold = policy["hold_fix"]
    target = decimal(hold["target_whs_ns"])
    guardband = decimal(hold["target_guardband_ns"])
    requested_margin = target + guardband
    candidate_limit = decimal(hold["candidate_slack_limit_ns"])
    scope = str(hold.get("collection_scope", ""))
    expected_profiles = {"480p60", "720p60", "1080p30", "1080p60"}
    per_profile = {}
    for name, margin in margins.items():
        required_increment = max(Decimal(0), requested_margin - margin)
        constrained_before = margin - requested_margin
        per_profile[name] = {
            "observed_worst_hold_slack_ns": str(margin),
            "required_increment_for_target_and_guardband_ns": str(required_increment),
            "temporary_constraint_slack_before_repair_ns": str(constrained_before),
            "selected_by_strict_candidate_limit": margin < candidate_limit,
            "slack_after_exact_required_increment_ns": str(margin + required_increment),
        }

    # Tcl uses -slack_lesser_than, so equality at the limit is intentionally
    # not selected; the equality case still satisfies the requested margin.
    def selected_by_candidate_query(slack: Decimal) -> bool:
        return slack < candidate_limit

    boundary_is_closed = not selected_by_candidate_query(candidate_limit)
    checks = {
        "all_four_static_profile_paths_are_recorded": set(profiles) == expected_profiles,
        "all_observed_worst_paths_were_missing_from_runtime_targets": all(
            record["runtime_target_present"] is False for record in profiles.values()
        ),
        "all_observed_signed_floor_failures_are_selected_for_repair": all(
            margin >= required_floor or margin < candidate_limit for margin in margins.values()
        ),
        "candidate_limit_covers_target_plus_guardband": candidate_limit >= requested_margin,
        "strict_boundary_is_mathematically_closed": boundary_is_closed and candidate_limit >= requested_margin,
        "bounded_profile_sweep_count_is_positive": int(hold.get("max_profile_sweeps", 0)) > 0,
        "observed_profiles_below_signed_floor": min(margins.values()) < required_floor,
        "collection_scope_covers_each_static_profile": scope == "per_static_profile",
        "target_plus_guardband_identity_closes_for_each_observed_path": all(
            decimal(record["slack_after_exact_required_increment_ns"]) >= requested_margin
            and decimal(record["temporary_constraint_slack_before_repair_ns"])
            + decimal(record["required_increment_for_target_and_guardband_ns"]) >= 0
            for record in per_profile.values()
        ),
    }
    return {
        "passed": all(checks.values()),
        "checks": checks,
        "mathematical_identity": "slack_after_repair = slack_before + max(0, target_whs + guardband - slack_before)",
        "closure_rule": "on the final shared DCP, every complete per-profile query must return zero paths with slack < candidate_slack_limit_ns",
        "physical_implementation_premise_proven": False,
        "physical_implementation_note": "This proves target selection and the conditional slack algebra; only the final Vivado reports and common-checkpoint sweeps prove physical closure.",
        "source_run_id": current_diagnostic.get("source_run_id"),
        "source_evidence_status": current_diagnostic.get("evidence_status"),
        "measured_profile_whs_ns": {name: str(value) for name, value in margins.items()},
        "observed_worst_paths": {
            name: f"{record['source']} -> {record['destination']}" for name, record in profiles.items()
        },
        "per_profile_exact_model": per_profile,
        "required_signed_floor_ns": str(required_floor),
        "requested_target_whs_ns": str(target),
        "requested_guardband_ns": str(guardband),
        "candidate_slack_limit_ns": str(candidate_limit),
        "required_minimum_margin_ns": str(requested_margin),
        "max_profile_sweeps": int(hold.get("max_profile_sweeps", 0)),
        "configured_collection_scope": scope,
        "collection_action": "repair each static profile, then recheck every profile on the final shared routed checkpoint; repeat bounded sweeps until all complete queries are empty",
    }


def route_detour_model(reference: dict[str, Any], policy: dict[str, Any]) -> dict[str, Any]:
    diagnostic = reference.get("current_hold_diagnostic", {})
    classes = diagnostic.get("boundary_hold_path_classes", [])
    hold = policy["hold_fix"]
    route_detours = hold.get("route_detours", [])
    target = decimal(hold.get("route_detour_target_whs_ns", "0"))
    fallback_method = str(hold.get("route_detour_fallback_method", "none"))
    fallback_min_delay = decimal(hold.get("route_detour_fallback_min_delay_ns", "0"))
    signed_floor = decimal(policy["timing"]["hold_whs_min_ns"])
    expected_profiles = {"480p60", "720p60", "1080p30", "1080p60"}
    detours_by_name = {str(item.get("name", "")): item for item in route_detours}
    class_names = {str(item.get("name", "")) for item in classes}
    per_class: dict[str, Any] = {}

    for item in classes:
        name = str(item["name"])
        configured = detours_by_name.get(name, {})
        baseline_slack = decimal(item["baseline_whs_ns"])
        baseline_route_ps = decimal(item["route_delay_ns"]) * Decimal(1000)
        required_route_ps = baseline_route_ps + max(Decimal(0), (target - baseline_slack) * Decimal(1000))
        configured_min_ps = Decimal(str(configured.get("min_delay_ps", 0)))
        configured_max_ps = Decimal(str(configured.get("max_delay_ps", 0)))
        route_pin_guardband_ps = configured_min_ps - required_route_ps
        estimated_slack = baseline_slack + (configured_min_ps - baseline_route_ps) / Decimal(1000)
        # Preserve the original reference data. TX now resides under the direction generate.
        path_identity_matches = all(
            item[key].startswith("inst/")
            and configured.get(key) == "inst/g_tx.tx/" + item[key].removeprefix("inst/")
            for key in ("from_pin", "route_pin", "to_pin")
        )
        profiles_match = set(item.get("profiles", [])) == expected_profiles
        per_class[name] = {
            "path_identity_matches_policy": path_identity_matches,
            "all_four_static_profiles_observed": profiles_match,
            "baseline_whs_ns": str(baseline_slack),
            "baseline_route_delay_ps": str(baseline_route_ps),
            "required_route_delay_for_target_ps": str(required_route_ps),
            "configured_min_delay_ps": str(configured_min_ps),
            "configured_max_delay_ps": str(configured_max_ps),
            "fallback_method": fallback_method,
            "fallback_min_delay_ns": str(fallback_min_delay),
            "route_pin_minimum_guardband_ps": str(route_pin_guardband_ps),
            "estimated_whs_ns_if_route_target_is_met": str(estimated_slack),
        }

    checks = {
        "route_target_strictly_exceeds_signed_floor": target > signed_floor,
        "all_boundary_path_classes_have_route_detours": class_names == set(detours_by_name),
        "all_path_pin_mappings_match_observed_reports": all(
            record["path_identity_matches_policy"] for record in per_class.values()
        ),
        "all_four_static_profiles_are_covered": all(
            record["all_four_static_profiles_observed"] for record in per_class.values()
        ),
        "every_route_target_has_positive_guardband": all(
            decimal(record["route_pin_minimum_guardband_ps"]) > 0
            for record in per_class.values()
        ),
        "estimated_whs_exceeds_target_for_each_class": all(
            decimal(record["estimated_whs_ns_if_route_target_is_met"]) >= target
            for record in per_class.values()
        ),
        "standard_hold_fallback_pressure_exceeds_route_target": (
            fallback_method == "standard_hold_fix" and fallback_min_delay > target
        ),
        "path_specific_hold_fix_fallback_is_above_route_target": (
            fallback_method == "standard_hold_fix" and fallback_min_delay > target
        ),
    }
    return {
        "passed": all(checks.values()),
        "checks": checks,
        "target_whs_ns": str(target),
        "fallback_method": fallback_method,
        "fallback_min_delay_ns": str(fallback_min_delay),
        "signed_whs_floor_ns": str(signed_floor),
        "source_run_id": diagnostic.get("source_run_id"),
        "source_evidence_status": diagnostic.get("evidence_status"),
        "physical_implementation_premise_proven": False,
        "physical_implementation_note": "The model bounds route-delay targets from measured baseline paths; only final Vivado profile reports prove the achieved WHS and setup impact.",
        "path_classes": per_class,
    }
def validate_hold_target_tables(
    candidates_path: Path,
    targets_path: Path,
    audit: dict[str, str],
    policy: dict[str, Any],
) -> dict[str, Any]:
    """Recompute every Tcl min-delay target and its deduplicated maximum."""
    hold = policy["hold_fix"]
    target_whs = decimal(hold["target_whs_ns"])
    guardband = decimal(hold["target_guardband_ns"])
    tolerance = Decimal("0.000002")  # Tcl stores the computed target to 1 ps.
    candidate_rows = list(csv.DictReader(candidates_path.open(encoding="utf-8"), delimiter="\t"))
    target_rows = list(csv.DictReader(targets_path.open(encoding="utf-8"), delimiter="\t"))
    aggregate: dict[tuple[str, str], tuple[Decimal, int]] = {}
    formula_mismatches = 0
    max_formula_error = Decimal(0)
    hold_requirement_min: Decimal | None = None
    hold_requirement_max: Decimal | None = None

    for row in candidate_rows:
        data_delay = decimal(row["data_delay_ns"])
        slack = decimal(row["slack_ns"])
        actual = decimal(row["target_min_delay_ns"])
        default_hold_requirement = data_delay - slack
        hold_requirement_min = default_hold_requirement if hold_requirement_min is None else min(hold_requirement_min, default_hold_requirement)
        hold_requirement_max = default_hold_requirement if hold_requirement_max is None else max(hold_requirement_max, default_hold_requirement)
        # set_min_delay M shifts the measured hold slack by -M. To ask the
        # optimizer for target_whs + guardband, constrain exactly that amount;
        # adding datapath_delay - slack here double-counts the default hold requirement.
        expected = target_whs + guardband
        error = abs(actual - expected)
        max_formula_error = max(max_formula_error, error)
        if expected <= 0 or error > tolerance:
            formula_mismatches += 1
        key = (row["from_pin"], row["to_pin"])
        if key in aggregate:
            previous, count = aggregate[key]
            aggregate[key] = (max(previous, actual), count + 1)
        else:
            aggregate[key] = (actual, 1)

    table = {(row["from_pin"], row["to_pin"]): row for row in target_rows}
    target_mismatches = 0
    for key, (expected_max, expected_count) in aggregate.items():
        row = table.get(key)
        if row is None:
            target_mismatches += 1
            continue
        if abs(decimal(row["target_ns"]) - expected_max) > tolerance:
            target_mismatches += 1
        if int(row["path_count"]) != expected_count:
            target_mismatches += 1
    target_mismatches += len(set(table) - set(aggregate))

    expected_candidates = int(audit.get("candidate_path_count", "-1"))
    expected_detail_rows = int(audit.get("candidate_detail_rows", "-1"))
    expected_targets = int(audit.get("unique_target_count", "-1"))
    checks = {
        "all_candidate_targets_match_exact_formula": formula_mismatches == 0,
        "deduplicated_target_table_matches_candidates": target_mismatches == 0,
        "candidate_detail_count_matches_audit": len(candidate_rows) == expected_candidates,
        "candidate_detail_rows_recorded": expected_detail_rows == len(candidate_rows),
        "unique_target_count_matches_audit": len(aggregate) == expected_targets,
    }
    return {
        "passed": all(checks.values()),
        "checks": checks,
        "candidate_count": len(candidate_rows),
        "unique_target_count": len(aggregate),
        "formula_mismatch_count": formula_mismatches,
        "maximum_formula_rounding_error_ns": str(max_formula_error),
        "aggregate_mismatch_count": target_mismatches,
        "target_whs_ns": str(target_whs),
        "target_guardband_ns": str(guardband),
        "default_hold_requirement_range_ns": [
            str(hold_requirement_min) if hold_requirement_min is not None else "none",
            str(hold_requirement_max) if hold_requirement_max is not None else "none",
        ],
    }


def build_model(reference: dict[str, Any], policy: dict[str, Any]) -> dict[str, Any]:
    return {
        "schema_version": 1,
        "avi_relocation": avi_relocation_proof(reference),
        "hold_margin": hold_target_model(reference, policy),
        "static_hold_coverage": static_hold_coverage_model(reference, policy),
        "route_detour_model": route_detour_model(reference, policy),
        "setup_path_class": fanout_model(reference),
    }


def rtl_structure_proof(project_root: Path) -> dict[str, Any]:
    tx_path = project_root / "ip/video_pipeline_1_0/hdl/embedded_video_ip_7series_tx.sv"
    source_path = project_root / "ip/video_pipeline_1_0/hdl/hdmi_pcm_packet_source.sv"
    tx = tx_path.read_text(encoding="utf-8")
    source = source_path.read_text(encoding="utf-8")
    avi = tx_path.with_name("hdmi_avi_infoframe.sv").read_text(encoding="utf-8")
    late_mux = re.search(r"packet_header\s*\[\s*7\s*:\s*0\s*\]\s*==\s*8'h82", tx)
    flags = {
        "top_level_avi_type_mux_removed": late_mux is None and "u_color_avi_infoframe" not in tx,
        "tx_passes_color_mode": ".AVI_COLOR_MODE(OUTPUT_COLOR_MODE)" in tx,
        "tx_passes_colorimetry": ".AVI_COLORIMETRY(USE_RUNTIME_VIDEO_PROFILE ? 2 : COLORIMETRY)" in tx,
        "runtime_csc_uses_hd_matrix": ".use_709(USE_RUNTIME_VIDEO_PROFILE ? active_h_active_size >= 1280 : COLORIMETRY != 0)" in tx,
        "runtime_avi_matches_csc": "(COLORIMETRY == 2 ? raster.width < 1280 : COLORIMETRY == 0) ? 2'b01 : 2'b10" in avi,
        "tx_passes_ycc_range": ".AVI_YCC_RANGE(YCC_RANGE)" in tx,
        "source_declares_color_parameters": all(
            f"parameter integer {name}" in source
            for name in ("AVI_COLOR_MODE", "AVI_COLORIMETRY", "AVI_YCC_RANGE")
        ),
        "both_source_generate_branches_use_color_parameters": source.count(
            ".COLOR_MODE(AVI_COLOR_MODE)"
        ) == 2 and source.count(".COLORIMETRY(AVI_COLORIMETRY)") == 2 and source.count(".YCC_RANGE(AVI_YCC_RANGE)") == 2,
    }
    return {"passed": all(flags.values()), "checks": flags}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--policy", type=Path, required=True)
    parser.add_argument("--reference", type=Path, required=True)
    parser.add_argument("--project-root", type=Path, required=True)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()

    import tomllib

    policy = tomllib.loads(args.policy.read_text(encoding="utf-8"))
    reference = json.loads(args.reference.read_text(encoding="utf-8"))
    result = build_model(reference, policy)
    result["rtl_structure"] = rtl_structure_proof(args.project_root)
    if not result["rtl_structure"]["passed"]:
        raise AssertionError(f"RTL no longer matches the modeled AVI relocation: {result['rtl_structure']['checks']}")
    payload = json.dumps(result, indent=2, sort_keys=True) + "\n"
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(payload, encoding="utf-8")
    print(payload, end="")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
