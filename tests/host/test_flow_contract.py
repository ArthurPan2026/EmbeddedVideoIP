"""Cross-check published adapter metadata, delivery and routed timing policy."""
from pathlib import Path
import sys
import tomllib
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
from validate_composite_timing import worst_slacks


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
