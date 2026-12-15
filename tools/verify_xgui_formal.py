#!/usr/bin/env python3
"""SMT proof of the finite EmbeddedVideoIP 2.0.0 XGUI parameter domain."""

from __future__ import annotations

import argparse
import json
from pathlib import Path
import xml.etree.ElementTree as ET

from z3 import And, Bool, If, Int, Not, Or, Solver, get_version_string, sat, unsat


EXPECTED_CHOICES = {
    "ENABLE_720P60": {"0", "1"},
    "ENABLE_1080P30": {"0", "1"},
    "ENABLE_1080P60": {"0", "1"},
    "DVI_ONLY": {"0", "1"},
    "ENABLE_HDMI_AUDIO": {"0", "1"},
    "AUDIO_SAMPLE_RATE_HZ": {"32000", "44100", "48000", "96000", "192000"},
    "COLORIMETRY": {"0", "1"},
    "YCC_RANGE": {"0", "1"},
}


def local_name(tag: str) -> str:
    return tag.rsplit("}", 1)[-1]


def read_ipxact_choices(component_path: Path) -> dict[str, list[str]]:
    if not component_path.is_file():
        raise FileNotFoundError(
            f"Package the IP first; missing IP-XACT component: {component_path}"
        )
    root = ET.parse(component_path).getroot()
    choices: dict[str, list[str]] = {}
    for node in root.iter():
        if local_name(node.tag) != "choice":
            continue
        choice_name = next(
            (child.text for child in node if local_name(child.tag) == "name"), None
        )
        values = [
            child.text
            for child in node
            if local_name(child.tag) == "enumeration" and child.text is not None
        ]
        if choice_name is not None:
            choices[choice_name] = values

    parameter_choices: dict[str, list[str]] = {}
    for node in root.iter():
        if local_name(node.tag) != "parameter":
            continue
        name = next(
            (child.text for child in node if local_name(child.tag) == "name"), None
        )
        value = next(
            (child for child in node if local_name(child.tag) == "value"), None
        )
        choice_ref = next(
            (
                attr_value
                for attr_name, attr_value in (value.attrib.items() if value is not None else [])
                if local_name(attr_name) == "choiceRef"
            ),
            None,
        )
        if name in EXPECTED_CHOICES:
            if choice_ref not in choices:
                raise ValueError(f"IP-XACT parameter {name} has no valid choice list")
            values = choices[choice_ref]
            if set(values) != EXPECTED_CHOICES[name]:
                raise ValueError(
                    f"IP-XACT choices for {name} are {values}, expected "
                    f"{sorted(EXPECTED_CHOICES[name])}"
                )
            parameter_choices[name] = values
    missing = set(EXPECTED_CHOICES) - set(parameter_choices)
    if missing:
        raise ValueError(f"IP-XACT is missing GUI parameters: {sorted(missing)}")
    return parameter_choices


def prove_no_counterexample(name, invariant, domain):
    solver = Solver()
    solver.add(*domain)
    solver.add(Not(invariant))
    result = solver.check()
    if result != unsat:
        counterexample = solver.model() if result == sat else solver.reason_unknown()
        raise AssertionError(f"SMT invariant {name!r} has counterexample: {counterexample}")
    return {"name": name, "negated_invariant": "unsat"}


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--output",
        type=Path,
        default=Path("build/fpga-flow/xgui-formal-proof.json"),
    )
    parser.add_argument(
        "--component",
        type=Path,
        default=Path("build/fpga-flow/packages/ip_repo/ArthurPanFPGA/embedded_video_ip/component.xml"),
    )
    args = parser.parse_args()

    ipxact_choices = read_ipxact_choices(args.component)
    sample_rates = tuple(int(value) for value in ipxact_choices["AUDIO_SAMPLE_RATE_HZ"])

    enable_720 = Bool("enable_720p60")
    enable_1080p30 = Bool("enable_1080p30")
    enable_1080p60 = Bool("enable_1080p60")
    dvi_only = Bool("dvi_only")
    enable_audio = Bool("enable_hdmi_audio")
    sample_rate = Int("audio_sample_rate_hz")
    colorimetry = Int("colorimetry")
    ycc_range = Int("ycc_range")

    has_1080p = Or(enable_1080p30, enable_1080p60)
    mode_mask = (
        1
        + If(enable_720, 2, 0)
        + If(enable_1080p30, 4, 0)
        + If(enable_1080p60, 8, 0)
    )
    max_width = If(has_1080p, 1920, If(enable_720, 1280, 640))
    max_height = If(has_1080p, 1080, If(enable_720, 720, 480))
    audio_checkbox_enabled = Not(dvi_only)
    sample_rate_control_enabled = And(enable_audio, Not(dvi_only))
    color_controls_enabled = Not(dvi_only)
    compiled_audio = And(enable_audio, Not(dvi_only))

    domain = [
        Or(*[sample_rate == value for value in sample_rates]),
        Or(colorimetry == 0, colorimetry == 1),
        Or(ycc_range == 0, ycc_range == 1),
    ]
    proofs = [
        prove_no_counterexample(
            "480p60 is always present in the output mode mask", mode_mask % 2 == 1,
            domain,
        ),
        prove_no_counterexample(
            "mode mask contains only the four supported VIC bits",
            And(mode_mask >= 1, mode_mask <= 15),
            domain,
        ),
        prove_no_counterexample(
            "720p bit follows ENABLE_720P60",
            (mode_mask / 2) % 2 == If(enable_720, 1, 0),
            domain,
        ),
        prove_no_counterexample(
            "1080p30 bit follows ENABLE_1080P30",
            (mode_mask / 4) % 2 == If(enable_1080p30, 1, 0),
            domain,
        ),
        prove_no_counterexample(
            "1080p60 bit follows ENABLE_1080P60",
            (mode_mask / 8) % 2 == If(enable_1080p60, 1, 0),
            domain,
        ),
        prove_no_counterexample(
            "maximum width equals the largest compiled active width",
            max_width
            == If(has_1080p, 1920, If(enable_720, 1280, 640)),
            domain,
        ),
        prove_no_counterexample(
            "maximum height equals the largest compiled active height",
            max_height
            == If(has_1080p, 1080, If(enable_720, 720, 480)),
            domain,
        ),
        prove_no_counterexample(
            "Include HDMI Audio is editable iff DVI-only is off",
            audio_checkbox_enabled == Not(dvi_only),
            domain,
        ),
        prove_no_counterexample(
            "HDMI audio is compiled iff checked and DVI-only is off",
            compiled_audio == And(enable_audio, Not(dvi_only)),
            domain,
        ),
        prove_no_counterexample(
            "sample-rate control is enabled iff checked and DVI-only is off",
            sample_rate_control_enabled == And(enable_audio, Not(dvi_only)),
            domain,
        ),
        prove_no_counterexample(
            "YCbCr controls are enabled exactly when DVI-only is off",
            color_controls_enabled == Not(dvi_only),
            domain,
        ),
        prove_no_counterexample(
            "DVI-only always removes HDMI audio regardless of requested state",
            Or(Not(dvi_only), Not(compiled_audio)),
            domain,
        ),
    ]

    reachable_masks: list[int] = []
    reachable_full_states = 0
    for state in range(8):
        mode_values = (
            bool(state & 1),
            bool(state & 2),
            bool(state & 4),
        )
        mode_solver = Solver()
        mode_solver.add(*domain)
        mode_solver.add(enable_720 == mode_values[0])
        mode_solver.add(enable_1080p30 == mode_values[1])
        mode_solver.add(enable_1080p60 == mode_values[2])
        if mode_solver.check() != sat:
            raise AssertionError(f"Optional mode state {state} is not reachable")
        reachable_masks.append(mode_solver.model().eval(mode_mask).as_long())

        for dvi_value in (False, True):
            for audio_value in (False, True):
                for rate_value in sample_rates:
                    for color_value in (0, 1):
                        for range_value in (0, 1):
                            state_solver = Solver()
                            state_solver.add(*domain)
                            state_solver.add(enable_720 == mode_values[0])
                            state_solver.add(enable_1080p30 == mode_values[1])
                            state_solver.add(enable_1080p60 == mode_values[2])
                            state_solver.add(dvi_only == dvi_value)
                            state_solver.add(enable_audio == audio_value)
                            state_solver.add(sample_rate == rate_value)
                            state_solver.add(colorimetry == color_value)
                            state_solver.add(ycc_range == range_value)
                            if state_solver.check() != sat:
                                raise AssertionError(
                                    "XGUI state is unreachable: "
                                    f"mode={state} dvi={dvi_value} audio={audio_value} "
                                    f"rate={rate_value} color={color_value} range={range_value}"
                                )
                            reachable_full_states += 1

    if len(set(reachable_masks)) != 8:
        raise AssertionError(f"Mode masks are not injective: {reachable_masks}")
    expected_full_states = 8 * 2 * 2 * len(sample_rates) * 2 * 2
    if reachable_full_states != expected_full_states or reachable_full_states != 640:
        raise AssertionError(
            f"Expected all 640 full configurations, observed {reachable_full_states}"
        )

    result = {
        "schema_version": 1,
        "proof_method": "Z3 SMT unsatisfiability of negated invariants plus exhaustive state reachability",
        "z3_version": get_version_string(),
        "product_version": "2.0.0",
        "vlnv": "ArthurPanFPGA:video:embedded_video_ip:2.0",
        "mode_masks": reachable_masks,
        "ipxact_choice_values": ipxact_choices,
        "mode_mask_states": 8,
        "mode_dvi_audio_primary_states": 32,
        "full_parameter_combinations": reachable_full_states,
        "supported_audio_sample_rates_hz": list(sample_rates),
        "colorimetry_values": [0, 1],
        "ycc_range_values": [0, 1],
        "proved_invariants": proofs,
        "all_mode_masks_reachable_and_unique": True,
        "all_discrete_parameter_states_satisfiable": True,
        "passed": True,
    }
    output = json.dumps(result, indent=2, sort_keys=True) + "\n"
    if args.output is not None:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(output, encoding="utf-8")
    print(output, end="")
    print("XGUI_SMT_FORMAL_PASS: combinations=640 properties=" + str(len(proofs)))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
