"""Evaluate two USER1 acquisitions and fail closed on lost frames, data or lock."""
from pathlib import Path
import json
import subprocess
import argparse
import time
import re
import hashlib
import math


# JTAG encoding, pixel clock in Hz, VIC, active and total geometry.
MODES = {
    "480p5994_43": (4, 27000000, 2, 720, 480, 858, 525),
    "480p5994_169": (5, 27000000, 3, 720, 480, 858, 525),
    "576p50_43": (6, 27000000, 17, 720, 576, 864, 625),
    "576p50_169": (7, 27000000, 18, 720, 576, 864, 625),
    "720p50": (8, 74250000, 19, 1280, 720, 1980, 750),
    "vga": (0, 25169492, 1, 640, 480, 800, 525),
    "720p60": (1, 74250000, 4, 1280, 720, 1650, 750),
    "1080p30": (2, 74250000, 34, 1920, 1080, 2200, 1125),
    "1080p60": (3, 148500000, 16, 1920, 1080, 2200, 1125),
}


def frame_rate(mode):
    _, hz, _, _, _, ht, vt = MODES[mode]
    return hz / (ht * vt)


def acquire():
    cmd = ["xsdb", str(Path(__file__).with_name("evip_scan.tcl"))]
    output = subprocess.check_output(cmd, text=True)
    rows = [[int(w, 16) for w in line.split()] for line in output.splitlines()
            if line.startswith("210decaf ")]
    if len(rows) != 3 or any(len(row) != 20 for row in rows):
        raise RuntimeError(output)
    return rows


SECONDS = {name: 8 for name in MODES}
SECONDS.update({"1080p60": 24, "720p50": 12})


def acr(hz, rate):
    n = {32000:4096, 44100:6272, 48000:6144, 88200:12544, 96000:12288, 176400:25088, 192000:24576}[rate]
    return [n, (hz*n + 64*rate)//(128*rate)]


def valid_acr(pair, hz, rate):
    n, cts = acr(hz, rate)
    if hz != 25169492:
        return pair == [n, cts]
    # USER1 snapshots are sparse. Test the exact adjacent pair here, and
    # check the cumulative sequence separately on consecutive ACR packets.
    base, remainder = divmod(1485000000*n, 59*128*rate)
    return pair[0] == n and base <= pair[1] <= base + bool(remainder)


def measured_acr_values(hz, rate):
    """Exact possible interval counts for the 100 MHz fractional fixture.
    Not an acceptance band for externally supplied N/CTS or fixed ACR.
    """
    n, _ = acr(hz, rate)
    frequency, divisor = (1485000000,59) if hz==25169492 else (hz,1)
    source, rem = divmod(100000000*n,128*rate)
    values = set()
    for duration in (source, source+bool(rem)):
        cycles, residual = divmod(duration*frequency,100000000*divisor)
        values.update((cycles,cycles+bool(residual)))
    return n, values


def verify(samples, goal, mode, rate=48000, *, ycc=False, measured=False):
    long_window = rate == 48000 and not ycc
    fps = frame_rate(mode)
    if goal != math.floor((SECONDS[mode] if long_window else 0.5)*fps):
        raise ValueError("Wrong observation length")
    return _verify_window(samples, goal, mode, rate, ycc, measured, long_window, False)


def _verify_window(samples, goal, mode, rate, ycc, measured, long_window, fault):
    code, hz, vic, width, height, ht, vt = MODES[mode]
    khz = round(hz / 1000)
    fps = frame_rate(mode)
    if len(samples)<(6 if long_window else 3) or any(len(r)!=20 or r[0]!=0x210decaf for r in samples):
        raise ValueError("Missing or malformed USER1 snapshots")
    first, last = samples[0], samples[-1]
    for left,right in zip(samples,samples[1:]):
        for idx in (1,2,3,4,7,10,11,15,16,17,18):
            if right[idx]<left[idx]:
                raise ValueError(f"Counter reset or rollover at index {idx}")
        if any(right[idx]==left[idx] for idx in (1,3,10,15)):
            raise ValueError("Video, audio or packets stopped")
    for row in samples:
        if (row[5] != first[5] or row[5] >> 28 != code or row[5] & 255 != 0xfb
                or not khz-80 <= (row[6] & 0x3ffff) <= khz+80):
            raise ValueError(f"link not locked or HPD missing: {row}")
        if row[8:10] != [height << 16 | width, vt << 16 | ht]:
            raise ValueError(f"wrong geometry: {row}")
        encoding = (row[12] >> 5) & 3
        matrix = (row[12] >> 14) & 3
        if (encoding, matrix) != ((2, 2 if width >= 1280 else 1) if ycc else (0, 0)):
            raise ValueError(f"Unexpected AVI encoding or matrix at {mode}: {row[12]:08x}")
        if measured:
            n, possible = measured_acr_values(hz,rate)
            acr_ok = row[13]==n and row[14] in possible
        else:
            acr_ok = valid_acr(row[13:15],hz,rate)
        if (row[12] >> 24) != vic or (row[12] >> 12 & 3) != (1 if vic in (1,2,17) else 2) or not acr_ok or row[19] & 7 != 6:
            raise ValueError(f"AVI, audio, mute or stream status: {row}")
    delta = [(b - a) & 0xffffffff for a, b in zip(first, last)]
    fields = {1:"frames", 2:"line_errors", 3:"samples", 4:"sample_errors",
              7:"pixel_errors", 10:"input_frames", 11:"drops", 15:"packets",
              16:"packet_errors", 17:"corrections", 18:"bad_frames"}
    counts = {key:delta[i] for i,key in fields.items()}
    if fault and any(b[4]-a[4] != b[3]-a[3] for a,b in zip(samples,samples[1:])):
        raise ValueError("Expected every substituted pair to mismatch the ramp")
    if (delta[4] != (delta[3] if fault else 0) or
            any(delta[i] for i in (2,7,11,16,17,18)) or not delta[15]):
        raise ValueError(counts)
    if not goal <= delta[1] <= goal+4*fps or abs(delta[10]-delta[1])>1:
        raise ValueError(counts)
    if abs(delta[3]-rate*delta[1]/fps)>rate/fps+100:
        raise ValueError(counts)
    return counts


def phy_pulses_ok(report, design):
    if design not in {"tx", "rx", "loop", "sd"}:
        return False
    expected = set()
    if design in ("tx","loop"):
        tx = "tx/" if design == "loop" else "g_tx.tx/hdmi_tx/"
        clk = "loop_u_tmds_bufio" if design == "loop" else "evip_1080p60_serial"
        for lane in ("clock", "data0", "data1", "data2"):
            for role in ("master", "slave"):
                expected.add((clk, "OSERDESE2/CLK", tx+f"u_{lane}_serdes/serializer_{role}/CLK"))
    if design != "tx":
        rx = "phy/" if design in ("loop","sd") else "g_rx.rx/phy/"
        expected.add(("serial_raw", "BUFIO/I", rx+"fast/I"))
        for i in range(3):
            for role in ("master", "slave"):
                for pin in ("CLK", "CLKB"):
                    expected.add(("serial_raw", "ISERDESE2/"+pin,
                                  rx+f"g_lane[{i}].receiver/des_{role}/{pin}"))
    clock = ""
    for line in report.splitlines():
        if line.startswith("Clock Name:"):
            clock = line.split()[-1]
        if not re.search(r"\s-\d+\.\d+\s", line):
            continue
        row = line.split()
        if len(row)!=10 or row[:3]!=["Min","Period","n/a"] or row[4]!="n/a":
            return False
        period = ["1.666","1.347","-0.319"] if row[3]=="BUFIO/I" else ["1.667","1.347","-0.320"]
        key = clock, row[3], row[-1]
        if row[5:8]!=period or key not in expected:
            return False
        expected.remove(key)
    return not expected


def timing_ok(t, pulses="", design="loop"):
    import math
    if not (len(t)==12 and all(math.isfinite(v) for v in t)
            and t[0]>=0.500 and t[4]>=0.200
            and all(t[i]==0 for i in (1,2,5,6))
            and all(t[i]>0 for i in (3,7,11))):
        return False
    if t[8]>=0:
        return t[9]==t[10]==0 and not re.search(r"\s-\d+\.\d+\s", pulses)
    limits = {"tx":(-2.562,8),"rx":(-4.161,13),"loop":(-6.723,21),"sd":(-4.161,13)}
    return t[8]==-0.320 and (t[9],t[10])==limits.get(design) and phy_pulses_ok(pulses,design)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--frames", type=int)
    ap.add_argument("--window-only", action="store_true")
    ap.add_argument("--output", type=Path, default=Path("loopback.json"))
    ap.add_argument("--mode", choices=MODES, required=True)
    args = ap.parse_args()
    fps = frame_rate(args.mode)
    if args.frames is None:
        args.frames = math.floor(SECONDS[args.mode]*fps)
    if args.frames != math.floor(SECONDS[args.mode]*fps):
        ap.error("Use the suite window for this mode")
    initial = acquire()
    print("baseline", initial[-1], flush=True)
    time.sleep(args.frames/fps)
    samples = initial + acquire()
    report = Path("timing.rpt").read_text()
    summary = re.search(r"WNS\(ns\).*?\n[^\n]*\n\s*([-0-9. \t]+)", report)
    if not summary:
        raise ValueError("Missing timing summary")
    timing = [float(x) for x in summary.group(1).split()]
    result = {"samples":samples, "mode":args.mode, "required_frames":args.frames,
              "bitstream_sha256":hashlib.sha256(Path("loop.bit").read_bytes()).hexdigest(),
              "timing":timing}
    args.output.write_text(json.dumps(result, indent=2))
    result["counts"] = verify(samples, args.frames, args.mode)
    args.output.write_text(json.dumps(result, indent=2))
    print("DIGITAL_WINDOW_PASS", result["counts"])
    if args.window_only:
        print("STA_NOT_EVALUATED")
        raise SystemExit(0)
    if not timing_ok(timing, Path("full_pulse.rpt").read_text()):
        raise ValueError(f"Timing not closed: {timing}")
    print("DIGITAL_WINDOW_AND_TIMING_SUMMARY_PASS", "PHY exceptions", int(timing[10]))
