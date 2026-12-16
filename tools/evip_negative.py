"""Mutation checks on copies of the actual USER1 acquisition logs."""
from pathlib import Path
import sys
import tempfile
from evip_board import validate_limits, validate_colors


def check(raw,label,validate):
    lines=raw.read_text().splitlines()
    scans=[i for i,line in enumerate(lines) if line.startswith("210decaf ")]
    validate(raw)
    rejected=0
    with tempfile.TemporaryDirectory(dir=raw.parent) as tmp:
        path=Path(tmp)/"bad.log"
        def reject(data):
            nonlocal rejected
            path.write_text("\n".join(data)+"\n")
            try:
                validate(path)
            except ValueError:
                rejected+=1
                return
            raise RuntimeError(f"accepted mutation {label} {rejected}")
        reject(lines[:scans[-1]]+lines[scans[-1]+1:])
        for i in scans[1::3]:
            for field in (0,2,4,5,7,8,9,11,12,13,14,16,17,18,19):
                words=lines[i].split()
                words[field]=f"{int(words[field],16)^1:08x}"
                reject(lines[:i]+[" ".join(words)]+lines[i+1:])
            reject(lines[:i]+[lines[i-1]]+lines[i+1:])
    print("NEGATIVE_PASS",label,rejected)


if __name__=="__main__":
    for arg in sys.argv[1:]:
        raw=Path(arg)
        name=raw.stem
        if name not in ("stress","dense","colors"):
            raise ValueError(name)
        check(raw,name,validate_colors if name=="colors" else lambda p:validate_limits(p,name))
