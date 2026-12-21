"""Cross-check published adapter metadata, delivery and routed timing policy."""
from pathlib import Path
import sys
import tomllib
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from validate_composite_timing import gray_pointer_paths, worst_slacks
from tempfile import TemporaryDirectory


def read(path):
    with (ROOT / path).open("rb") as stream:
        return tomllib.load(stream)


class FlowContractTests(unittest.TestCase):
    def setUp(self):
        self.project = read("fpga-project.toml")
        self.design = read(self.project["ip"]["contracts"]["design"])
        self.workflow = self.project["workflow"]

    def test_independent_slack_minima(self):
        def row(setup, hold):
            return {"checks": {"timing_summary": {"wns_ns": setup, "whs_ns": hold}}}

        self.assertEqual(worst_slacks({"a": row(0.499, 0.307), "b": row(0.600, 0.198)}),
                         {"worst_wns_ns": 0.499, "worst_whs_ns": 0.198})
        with self.assertRaises(ValueError):
            worst_slacks({})
        with self.assertRaises(KeyError):
            worst_slacks({"missing": {}})

    def test_gray_paths_require_both_constrained_two_stage_buses(self):
        policy = read("contracts/timing_gate_policy.toml")
        prefix = "inst/g_tx.tx/hdmi_tx/u_audio_fifo/"
        def row(src, dest):
            return (f"1 CDC-6 Warning Multi-bit synchronized with ASYNC_REG property 2 "
                    f"Max Delay Datapath Only {prefix}{src}_reg[4:0]/C {prefix}{dest}_reg[4:0]/D")
        text = row("rd_gray", "rd_gray_wsync1") + "\n" + row("wr_gray", "wr_gray_rsync1")
        with TemporaryDirectory() as work:
            path = Path(work) / "cdc.rpt"
            def counts(data):
                path.write_text(data, encoding="utf-8")
                result = gray_pointer_paths(path, policy)
                return result["read_gray_paths"], result["write_gray_paths"]
            self.assertEqual(counts(text), (1, 1))
            self.assertEqual(counts(text.replace("property 2", "property 1")), (0, 0))
            self.assertEqual(counts(text.replace("Max Delay Datapath Only", "False Path")), (0, 0))
            self.assertEqual(counts(text.replace("rd_gray_wsync1", "rd_gray_wsync2")), (0, 1))
            self.assertEqual(counts(text.replace("[4:0]", "[3:0]")), (0, 0))
            self.assertEqual(counts(text + "\n" + text), (2, 2))

    def test_both_timing_profiles_match_signoff_policy(self):
        policy = read("contracts/timing_gate_policy.toml")["timing"]
        thresholds = {"worst_wns_ns": policy["setup_wns_min_ns"],
                      "worst_whs_ns": policy["hold_whs_min_ns"]}
        self.assertEqual(self.design["timing"]["setup_margin_ns"], thresholds["worst_wns_ns"])
        self.assertEqual(self.design["timing"]["hold_margin_ns"], thresholds["worst_whs_ns"])
        gates = self.project["ip"]["acceptance"]["metrics"]
        for name in ("composite_audio_on_timing", "composite_audio_on_ycbcr_timing"):
            selected = [g for g in gates if g["stage"] == name]
            self.assertEqual({g["key"]: g["min"] for g in selected}, thresholds)
            for gate in selected:
                self.assertIn(gate["report"], self.workflow["stages"][name]["outputs"])

    def test_existing_archives_and_independent_guides(self):
        metadata = read("contracts/ip-manifest.toml")
        self.assertEqual(metadata["version"], self.project["project"]["version"])
        artifacts = self.project["delivery"]["artifacts"]
        for role, asset in (("vivado_ip", "ip_asset"), ("zynq7000_ps", "ps_asset")):
            self.assertEqual(artifacts[role], self.workflow["bundle"]["artifacts"][role])
            self.assertEqual(Path(artifacts[role]).name, metadata[asset])
            self.assertIn(artifacts[role], self.workflow["stages"]["release"]["outputs"])
        self.assertCountEqual([artifacts["manual_en"], artifacts["manual_zh"]],
                              self.workflow["stages"]["product_guides"]["outputs"])
        self.assertFalse(self.project["documentation"]["embed"])

    def test_requirements_cover_required_regressions(self):
        policy = self.project["release"]
        required = set(policy["required_stages"])
        for suite in policy["required_suites"]:
            required.update(self.workflow["suites"][suite])
        mapped = {stage for req in self.design["requirements"] for name in req["tests"]
                  for stage in self.workflow["suites"].get(name, [name])}
        self.assertEqual(mapped, required)
        self.assertIn("rx_protocol_regression", required)
