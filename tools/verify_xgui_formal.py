#!/usr/bin/env python3
"""SMT proof of the finite EmbeddedVideoIP 3.0.0 XGUI parameter domain."""

from __future__ import annotations

import argparse
import json
import subprocess
from pathlib import Path
import xml.etree.ElementTree as ET

from z3 import And, BitVec, If, Not, Or, Solver, get_version_string, sat, unsat


EXPECTED_CHOICES = {
    "DIRECTION": {"0", "1"},
    "RX_ENABLE_YCC": {"0", "1"},
    "DVI_ONLY": {"0", "1"},
    "ENABLE_HDMI_AUDIO": {"0", "1"},
    "EXTERNAL_AUDIO_REF": {"0", "1"},
    "MANAGED_AUDIO": {"0", "1"},
    "AUDIO_REALTIME": {"0", "1"},
    "AUDIO_TAGGED": {"0", "1"},
    "AUDIO_STOP_ON_LOSS": {"0", "1"},
    "AUDIO_SAMPLE_RATE_HZ": {"32000", "44100", "48000", "88200", "96000", "176400", "192000"},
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

    component = ET.parse(args.component).getroot()
    identity = {local_name(c.tag): c.text for c in component}
    if [identity[k] for k in ("vendor", "library", "name", "version")] != [
        "ArthurPanFPGA", "video", "embedded_video_ip", "3.0"
    ] or [c.text for c in component.iter() if local_name(c.tag) == "coreRevision"] != ["1"]:
        raise ValueError("Unexpected component identity")
    gui, = (args.component.parent / "xgui").glob("*.tcl")
    script = """
proc get_property {name parameter} {return $parameter}
proc set_property {args} {}
source [encoding convertfrom utf-8 [binary decode hex %s]]
for {set m -1} {$m <= 512} {incr m} {
    puts "$m [validate_PARAM_VALUE.SUPPORTED_VICS $m] [_evip_derived_width $m] [_evip_derived_height $m]"
}
""" % str(gui.resolve()).encode().hex()
    trace = subprocess.run(["tclsh"],input=script,text=True,capture_output=True,check=True)
    if trace.stderr or len(trace.stdout.splitlines()) != 514:
        raise ValueError(trace.stderr or "Incomplete XGUI sweep")
    modes = [(640,480),(1280,720),(1920,1080),(1920,1080),
             (720,480),(720,480),(720,576),(720,576),(1280,720)]
    masks = []
    for index, line in enumerate(trace.stdout.splitlines(), -1):
        raw, valid, w, h = line.split()
        legal = 1 <= index <= 511 and index % 2 == 1
        if int(raw) != index or valid != ("true" if legal else "false"):
            raise AssertionError(line)
        if legal:
            active = [m for i,m in enumerate(modes) if index & (1 << i)]
            if (int(w),int(h)) != tuple(map(max,zip(*active))):
                raise AssertionError(line)
            masks.append(index)
    mask = BitVec("mask",9)
    domain = [(mask & 1) == 1]
    width = If(mask & 12 != 0,1920,If(mask & 258 != 0,1280,If(mask & 240 != 0,720,640)))
    height = If(mask & 12 != 0,1080,If(mask & 258 != 0,720,If(mask & 192 != 0,576,480)))
    proofs = [prove_no_counterexample(
        f"Enabled mode {i} fits the derived dimensions",
        Or(mask & (1 << i) == 0, And(width >= w, height >= h)),domain)
        for i,(w,h) in enumerate(modes)]
    for label, dim, axis in (("width",width,0),("height",height,1)):
        proofs.append(prove_no_counterexample(
            f"An enabled mode attains the declared {label}",
            Or(*[And(mask & (1 << i) != 0,dim == m[axis]) for i,m in enumerate(modes)]),domain))
    result = dict(product_version="3.0.0", z3_version=get_version_string(),
                  mode_masks=masks,mode_mask_states=len(masks),ipxact_choice_values=ipxact_choices,
                  supported_audio_sample_rates_hz=sample_rates,proved_invariants=proofs,passed=True)
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2)+"\n",encoding="utf-8")
    print(f"XGUI_SMT_FORMAL_PASS: masks={len(masks)} properties={len(proofs)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
