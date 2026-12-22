"""Replay the implementation and steady-state evidence, independently of CTS."""
import argparse
import hashlib
import json
import re
from pathlib import Path

from check_evip_loopback import MODES, SECONDS, timing_ok, verify
from evip_board import cable_edid, read_steps, validate_transitions, validate_sd


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def compare_scan(steps, raw, sd):
    require(len(steps)==len(raw), "Incomplete scan log")
    seen=set()
    windows={}
    for step,(mode,seconds,rows) in zip(steps,raw):
        require(step["mode"]==mode, "Scan order mismatch")
        duration = (3 if mode in ("480p60","576p50") else 0) if sd else (
            0 if mode in seen else SECONDS[mode])
        require(seconds==duration and len(rows)==(6 if duration else 3), "Scan length mismatch")
        require(step["rows"]==(rows if sd else rows[:3]), "Raw snapshot mismatch")
        if duration:
            windows[mode]=rows
        seen.add(mode)
    return windows


def review_implementation(directory, design):
    prefix = "" if design in ("loop","sd") else "routed_"
    timing = (directory / (prefix + "timing.rpt")).read_text()
    for check in ("no_clock", "unconstrained_internal_endpoints", "multiple_clock",
                  "generated_clocks", "loops", "latch_loops", "pulse_width_clock"):
        require(re.findall(r"checking "+check+r" \((\d+)\)", timing) == ["0","0"],
                f"{design}: missing or nonzero {check}")
    log_path = directory / "vivado.log"
    if not log_path.exists():
        log_path = directory / "batch.log"
    log = log_path.read_text()
    require("Vivado" in log and "write_bitstream" in log, "Missing implementation transcript")
    require(not re.search(r"^(?:ERROR|CRITICAL WARNING):", log, re.M), "Build diagnostics")
    route = (directory / "route.rpt").read_text()
    nets = [int(re.search(r"# of "+name+r"\.+\s*:\s*(\d+)", route)[1])
            for name in ("routable nets", "fully routed nets", "nets with routing errors")]
    require(nets[0] == nets[1] > 0 and not nets[2], "Incomplete routing")
    match = re.search(r"WNS\(ns\).*?\n[^\n]*\n\s*([-0-9. \t]+)", timing)
    require(match, "Missing timing report")
    t = list(map(float, match[1].split()))
    pulses = (directory / "full_pulse.rpt").read_text()
    require(timing_ok(t, pulses, design), (design, t))
    if t[10]:
        first = next(x for x in pulses.splitlines() if x.startswith("Min Period"))
        for invalid in (pulses.replace(first, "", 1), pulses + "\n" + first,
                        pulses.replace(first, first+"X", 1)):
            require(not timing_ok(t, invalid, design), "False PHY approval")
    for index, value in ((0, .499), (4, .199), (1, -.001), (5, -.001)):
        altered = t.copy()
        altered[index] = value
        require(not timing_ok(altered, pulses, design), "Margin gate failure")
    cdc = (directory / "cdc.rpt").read_text()
    require("CDC-" in cdc and not re.search(r"^CDC-\d+\s+Critical", cdc, re.M), "CDC")
    skew = (directory / "skew.rpt").read_text()
    require("VIOLATED" not in skew and skew.count("Slack (MET)") >= {"rx":1,"sd":5}.get(design,7), "Skew")
    print(design, "WNS", t[0], "WHS", t[4], "exceptions", int(t[10]), "CDC/skew checked")
    return t


def review(directory, design, samples=None):
    t = review_implementation(directory, design)
    if design == "sd":
        digest = hashlib.sha256((directory/"loop.bit").read_bytes()).hexdigest()
        data = json.loads((samples/"sd.json").read_text())
        validate_sd(data,digest)
        require(data["ddc"]==cable_edid(samples/"sd.log",samples/"protocol.log"),"DDC raw record mismatch")
        compare_scan(data["steps"],list(read_steps(samples/"sd.log")),True)
        print("DVI recovery",digest)
    if design == "loop":
        digest = hashlib.sha256((directory/"loop.bit").read_bytes()).hexdigest()
        samples = samples or directory
        switches = json.loads((samples/"switches.json").read_text())
        validate_transitions(switches, digest)
        windows=compare_scan(switches["steps"],list(read_steps(samples/"board.log")),False)
        for mode in MODES:
            data = json.loads((samples/(mode+".json")).read_text())
            require(data["bitstream_sha256"] == digest and data["timing"] == t, "Image mismatch")
            require(data["mode"] == mode, "Mode mismatch")
            require(data["samples"]==windows[mode],"Raw window mismatch")
            start = data["samples"][0]
            step = next(s for s in switches["steps"] if s["mode"]==mode)
            require(data["samples"][:3]==step["rows"], "Window does not match switch")
            require(all(start[j]==0 for j in (2,4,7,11,16,17,18)), "Pre-window error")
            counts = verify(data["samples"], data["required_frames"], mode)
            require(data["counts"] == counts, "Window mismatch")
            print(mode, digest, counts)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    for key in ("tx", "rx", "loop","sd"):
        parser.add_argument("--"+key, type=Path, required=True)
    parser.add_argument("--samples",type=Path,required=True)
    args = parser.parse_args()
    for design in ("tx","rx","sd","loop"):
        review(getattr(args,design), design, args.samples)
