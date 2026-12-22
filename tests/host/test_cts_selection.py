"""A trace from an unrelated workspace must never satisfy the CTS model gate."""
import hashlib
import json
import os
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT/"tools"))
from validate_cts730_model import dependency_traces


class TraceSelection(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.outputs = {}
        self.rtl = self.root/"build"/"run"/"rtl"
        for name in ("a","b"):
            for leaf in ("run.log","bench.json","cts730_packet_trace.csv"):
                path = self.rtl/name/leaf
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(name+leaf)
                self.outputs[path.relative_to(self.root).as_posix()] = hashlib.sha256(path.read_bytes()).hexdigest()

    def check(self):
        deps = {"source": {"outputs": self.outputs}}
        with patch.dict(os.environ, FPGA_FLOW_DEPENDENCIES_JSON=json.dumps(deps)):
            return dependency_traces(self.root, "source", ["a","b"])

    def test_bound_output(self):
        self.assertEqual(self.rtl, self.check())

    def test_modified_trace(self):
        (self.rtl/"a"/"cts730_packet_trace.csv").write_text("changed")
        with self.assertRaisesRegex(ValueError,"changed"):
            self.check()

    def test_missing_receipt(self):
        self.outputs.pop("build/run/rtl/b/bench.json")
        with self.assertRaisesRegex(ValueError,"incomplete"):
            self.check()

    def test_mixed_runs(self):
        other = self.root/"build"/"old"/"rtl"
        other.mkdir(parents=True)
        (self.rtl/"b").rename(other/"b")
        self.outputs = {k.replace("/run/rtl/b/","/old/rtl/b/"): v for k,v in self.outputs.items()}
        with self.assertRaisesRegex(ValueError,"mixed"):
            self.check()
