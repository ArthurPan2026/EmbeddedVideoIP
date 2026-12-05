#!/usr/bin/env python3
"""Run project host tests without inheriting FPGAFlow run-directory overrides."""
from __future__ import annotations

import os
from pathlib import Path
import subprocess
import sys


ROOT = Path(__file__).resolve().parents[1]


def main() -> int:
    env = {key: value for key, value in os.environ.items()
           if not key.startswith("FPGA_FLOW_")}
    env["PYTHONPATH"] = str(ROOT) + os.pathsep + env.get("PYTHONPATH", "")
    subprocess.run(
        [sys.executable, "-m", "unittest", "discover",
         "-s", str(ROOT / "tests" / "host"), "-p", "test_*.py", "-v"],
        check=True,
        cwd=ROOT,
        env=env,
    )
    print("HOST_TOOLS_TESTS_PASS")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
