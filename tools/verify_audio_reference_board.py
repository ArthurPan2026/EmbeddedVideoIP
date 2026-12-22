"""Capture or replay loopback evidence. JTAG programming is opt-in."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import subprocess

from check_evip_loopback import MODES, SECONDS, frame_rate, verify, _verify_window
from evip_board import read_steps
from review_evip_reports import review_implementation


def check_window(rows, mode, rate, *, measured=False):
    duration = SECONDS[mode] if rate == 48000 else 0.5
    result = verify(rows, math.floor(frame_rate(mode) * duration), mode, rate, measured=measured)
    # Five formerly reserved bits on USER1. The 4-bit count wraps modulo 16.
    states = [row[19] >> 27 for row in rows]
    if len(set(states)) != 1 or not states[0] & 16:
        raise ValueError((mode, "reference loss or unlock", states))
    result["ref_loss_mod16"] = states[0] & 15
    result["cts_observed"] = sorted({row[14] for row in rows})
    return result


def replay_recovery(directory, digest):
    raw = directory / "recovery.log"
    scan = Path(__file__).resolve().with_name("evip_scan.tcl")
    expected = [digest, hashlib.sha256(scan.read_bytes()).hexdigest(),
                hashlib.sha256(raw.read_bytes()).hexdigest()]
    if [line.split()[0] for line in (directory / "recovery.sha256").read_text().splitlines()] != expected:
        raise ValueError("recovery image, scan script or log mismatch")
    windows = [("r10_vga",60), ("r15_vga",2), ("r10_vga",8)]
    states = set()
    results = []
    for target,(mode,seconds,rows) in zip(windows,read_steps(raw),strict=True):
        if (mode,seconds) != target or len(rows)!=6:
            raise ValueError(("incomplete recovery window",target))
        counts = _verify_window(rows,math.floor(frame_rate("vga")*seconds),
                                "vga",48000,False,True,True,mode=="r15_vga")
        states.update(row[19] >> 27 for row in rows)
        results.append(dict(mode=mode,seconds=seconds,counts=counts))
    if len(states)!=1 or not next(iter(states)) & 16:
        raise ValueError(("RX lost reference",states))
    print("RECOVERY_WINDOWS_PASS",json.dumps(results))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("directory", type=Path)
    parser.add_argument("--rate", type=int, default=48000,
                        choices=(32000,44100,48000,88200,96000,176400,192000))
    parser.add_argument("--program", action="store_true")
    parser.add_argument("--matrix", action="store_true")
    parser.add_argument("--recovery", action="store_true", help="Offline VGA loss and recovery replay")
    args = parser.parse_args()
    rates = (32000,44100,48000,88200,96000,176400,192000)
    directory = args.directory.resolve()
    margins = review_implementation(directory, "loop")
    image = directory / "loop.bit"
    digest = hashlib.sha256(image.read_bytes()).hexdigest()
    if args.recovery:
        if args.matrix or args.program or args.rate!=48000:
            parser.error("recovery is offline only, VGA 48 kHz")
        return replay_recovery(directory,digest)
    prefix = directory / ("matrix" if args.matrix else "reference-" + str(args.rate))
    raw = prefix.with_suffix(".log")
    identity = prefix.with_suffix(".sha256")
    order = ["1080p60","vga",*(m for m in MODES if m not in ("1080p60","vga"))]
    windows = [(mode, SECONDS[mode] if args.rate == 48000 else 0) for mode in order]
    if args.matrix:
        if args.rate != 48000:
            parser.error("matrix starts with 48 kHz")
        windows = [(f"r{i}_{mode}",SECONDS[mode] if i==2 else 0) for mode in order for i in (2,0,1,3,4,5,6)]
        # Also exercise AUTO via the separately paced fixture at VGA,
        # including the maximum-rate transition back to 48 kHz.
        windows += [(f"r{i+8}_vga",SECONDS["vga"] if i==2 else 0)
                    for i in (0,1,3,4,5,6,2)]
    if args.program:
        script = Path(__file__).resolve().with_name("evip_scan.tcl")
        cmd = ["xsdb",str(script),str(image),"-suite" if args.rate == 48000 and not args.matrix else "-audio"]
        for mode, seconds in windows:
            cmd.extend([mode,str(seconds)])
        with raw.open("x") as out:
            subprocess.run(cmd, cwd=directory, stdout=out, stderr=subprocess.STDOUT,
                           timeout=300, check=True)
        identity.write_text(digest+" "+hashlib.sha256(raw.read_bytes()).hexdigest())
    if identity.read_text().split() != [digest,hashlib.sha256(raw.read_bytes()).hexdigest()]:
        raise ValueError("image or capture mismatch")
    counts = {}
    for expected,(mode,seconds,rows) in zip(windows,read_steps(raw),strict=True):
        if (mode,seconds) != expected:
            raise ValueError((mode,seconds,expected))
        if len(rows) != (6 if seconds else 3) or any(len(row)!=20 for row in rows):
            raise ValueError(("incomplete acquisition",mode))
        if args.matrix:
            code,name = mode.split("_",1)
            counts[mode] = check_window(rows,name,rates[int(code[1:])%8],measured=True)
        else:
            counts[mode] = check_window(rows,mode,args.rate)
        print(mode, counts[mode],flush=True)
    result = dict(rate=rates if args.matrix else args.rate,sha256=digest,timing=margins,counts=counts)
    prefix.with_suffix(".json").write_text(json.dumps(result,indent=2))
    print("LOOP_REFERENCE_PASS",result["rate"],len(counts))


if __name__ == "__main__":
    main()
