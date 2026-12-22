from __future__ import annotations

import json
from pathlib import Path
import re
import unittest


ROOT = Path(__file__).resolve().parents[2]


class ContractTests(unittest.TestCase):
    def _load(self, name: str) -> dict:
        return json.loads((ROOT / "contracts" / name).read_text(encoding="utf-8"))

    def test_video_contract_matches_composite_rtl_and_public_api(self) -> None:
        contract = self._load("video_contract.json")
        top = (ROOT / "ip/video_pipeline_1_0/hdl/embedded_video_ip_top.v").read_text()
        core = (ROOT / "ip/video_pipeline_1_0/hdl/embedded_video_ip_axis_core.sv").read_text()
        tx = (ROOT / "ip/video_pipeline_1_0/hdl/embedded_video_ip_7series_tx.sv").read_text()
        header = (ROOT / "software/video_out.h").read_text()
        self.assertIn("input wire [23:0] s_axis_video_tdata", top)
        datapath = (ROOT / "ip/video_pipeline_1_0/hdl/evip_tx.v").read_text()
        self.assertIn("localparam [8:0] OUTPUT_MODE_MASK", datapath)
        self.assertIn("output wire [23:0] m_axis_video_tdata", top)
        self.assertIn("parameter integer DIRECTION", top)
        self.assertIn("parameter integer DVI_ONLY", top)
        self.assertIn("output_color_ycbcr", datapath)
        self.assertIn("TUSER[0]", core)
        self.assertIn("TDATA[23:16]=R", core)
        self.assertIn("TDATA[15:8]=B", core)
        self.assertIn("TDATA[7:0]=G", core)
        self.assertIn("s_axis_video_tready = m_axis_video_tready", core)
        self.assertIn("active_video_vic <= fmt.vic", tx)
        catalog = self._load(contract["format_catalog"])
        self.assertEqual([r[1] for r in catalog["formats"]], [1,4,34,16,2,3,17,18,19])
        self.assertEqual(set(contract["receiver"]["vic"]), set(catalog["edid_order"]))
        self.assertIn("candidate_control[12:9]", core)
        self.assertIn("status_value[28:25]", core)
        self.assertEqual(contract["input"]["interface"], "AMD AXI4-Stream Video")
        self.assertEqual(contract["input"]["data_width_bits"], 24)
        self.assertFalse(contract["scaling_in_evip"])
        self.assertIn("VideoOut_ConfigureMode", header)
        self.assertIn("VideoEdidSelection", header)

    def test_pcm_contract_matches_transport_and_acr_rtl(self) -> None:
        contract = self._load("pcm_contract.json")
        top = (ROOT / "ip/video_pipeline_1_0/hdl/embedded_video_ip_top.v").read_text()
        source = (ROOT / "ip/video_pipeline_1_0/hdl/hdmi_pcm_packet_source.sv").read_text()
        acr = (ROOT / "ip/video_pipeline_1_0/hdl/hdmi_acr_packet.sv").read_text()
        self.assertIn("input wire [47:0] s_axis_audio_pcm_tdata", top)
        self.assertEqual(contract["data_width_bits"], 48)
        self.assertEqual(contract["sample_width_bits"], 24)
        self.assertEqual(contract["channels"], {"left": "TDATA[23:0]", "right": "TDATA[47:24]"})
        self.assertIn("gain_sample_left <= $signed(fifo_rd_data[23:0])", source)
        self.assertIn("gain_sample_right <= $signed(fifo_rd_data[47:24])", source)
        self.assertIn("gain_product_left <= gain_sample_left * gain_coefficient", source)
        self.assertIn("gain_product_right <= gain_sample_right * gain_coefficient", source)
        supported = {int(value.replace("_", "")) for value in re.findall(
            r"AUDIO_SAMPLE_RATE_HZ != ([0-9_]+)", acr)}
        self.assertEqual(set(contract["sample_rates_hz"]), supported)
        self.assertEqual(contract["acr_n"], {"32000": 4096, "44100": 6272, "48000": 6144, "88200": 12544, "96000": 12288, "176400": 25088, "192000": 24576})


if __name__ == "__main__":
    unittest.main()
