"""Check additional static TX rates against physical RX snapshots."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import subprocess
import tempfile
import time

from check_evip_loopback import MODES, frame_rate, verify
from evip_board import read_steps
from review_evip_reports import review_implementation

ORDER = ("1080p60", *(m for m in MODES if m != "1080p60"))
RATES = (32000, 44100, 88200, 96000, 176400, 192000)


def measure(directory, rate, output, deadline, *, ycc=False, captured=None):
    label = "ycc444" if ycc else f"audio-{rate}"
    timing = review_implementation(directory, "loop")
    image = directory / "loop.bit"
    digest = hashlib.sha256(image.read_bytes()).hexdigest()
    cmd = ["xsdb", str(Path(__file__).resolve().with_name("evip_scan.tcl")), "loop.bit", "-audio"]
    for mode in ORDER:
        cmd.extend([mode, "0"])
    raw = output / f"{label}.log"
    if captured is None:
        with raw.open("w") as log:
            subprocess.run(cmd, cwd=directory, stdout=log, stderr=subprocess.STDOUT,
                           check=True, timeout=deadline-time.monotonic())
    elif captured != (image, digest):
        raise ValueError("Acquisition image mismatch")
    counts = {}
    for index, (expected, step) in enumerate(zip(ORDER, read_steps(raw), strict=True)):
        mode, seconds, rows = step
        if mode != expected or seconds or len(rows) != 3:
            raise ValueError((mode, seconds, len(rows)))
        for row in rows:
            if (row[5] >> 21 & 127) != index or any(row[j] for j in (2,4,7,11,16,17,18)):
                raise ValueError((rate, mode, row))
        counts[mode] = verify(rows, math.floor(frame_rate(mode)*0.5), mode, rate, ycc=ycc)
    if hashlib.sha256(image.read_bytes()).hexdigest() != digest:
        raise ValueError("Image changed")
    result = dict(encoding="YCbCr444" if ycc else "RGB", rate=rate, bitstream_sha256=digest, timing=timing, counts=counts)
    (output / f"{label}.json").write_text(json.dumps(result, indent=2))
    print("WINDOW_PASS", label, len(counts), flush=True)
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("prefix")
    parser.add_argument("rates", nargs="+", type=int, choices=RATES)
    args = parser.parse_args()
    start = time.monotonic()
    output = Path(tempfile.mkdtemp(dir=Path(args.prefix).resolve().parent, prefix="audio-"))
    print(output, flush=True)
    for rate in args.rates:
        measure(Path(args.prefix+str(rate)).resolve(), rate, output, start+295)
    print("seconds", time.monotonic()-start)
