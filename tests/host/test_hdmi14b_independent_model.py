"""Unit and cross-consistency tests for the independent HDMI 1.4b reference model."""

from __future__ import annotations

import pathlib
import random
import re
import sys
import unittest

_HERE = pathlib.Path(__file__).resolve().parent
_ROOT = _HERE.parents[1] if _HERE.name == "host" and _HERE.parent.name == "tests" else _HERE
if (_ROOT / "tools" / "hdmi14b_independent_model.py").is_file():
    sys.path.insert(0, str(_ROOT / "tools"))
else:
    sys.path.insert(0, str(_HERE))
import hdmi14b_independent_model as ref


def make_data_island(packets: list[tuple[int, list[int]]]) -> list[tuple[int, int, int]]:
    """Build valid 10-bit TMDS symbols for a complete Data Island (control + preamble + GB + packets + GB + control)."""
    ctl = {v: k for k, v in ref.CONTROL_WORDS.items()}
    symbols: list[tuple[int, int, int]] = []
    symbols.extend([(ctl[(0, 0)], ctl[(0, 0)], ctl[(0, 0)])] * 4)
    symbols.extend([(ctl[(0, 0)], ctl[(0, 1)], ctl[(0, 1)])] * 8)
    gb0 = ref.NIBBLE_TO_TERC4[0b1100]
    symbols.extend([(gb0, ref.DATA_GUARD_CH1_CH2, ref.DATA_GUARD_CH1_CH2)] * 2)
    for p_idx, (hdr24, subs56) in enumerate(packets):
        hdr_cw = hdr24 | (ref.bch_ecc(hdr24, 24) << 24)
        sub_cws = [s | (ref.bch_ecc(s, 56) << 56) for s in subs56]
        for b in range(32):
            d3 = 0 if (p_idx == 0 and b == 0) else 1
            d2 = (hdr_cw >> b) & 1
            n0 = (d3 << 3) | (d2 << 2)
            n1 = sum(((sub_cws[sp] >> (2 * b)) & 1) << sp for sp in range(4))
            n2 = sum(((sub_cws[sp] >> (2 * b + 1)) & 1) << sp for sp in range(4))
            symbols.append((ref.NIBBLE_TO_TERC4[n0], ref.NIBBLE_TO_TERC4[n1], ref.NIBBLE_TO_TERC4[n2]))
    symbols.extend([(gb0, ref.DATA_GUARD_CH1_CH2, ref.DATA_GUARD_CH1_CH2)] * 2)
    symbols.extend([(ctl[(0, 0)], ctl[(0, 0)], ctl[(0, 0)])] * 32)
    return symbols


class IndependentHdmiModelTests(unittest.TestCase):
    def test_tmds_video_round_trip_all_bytes_and_disparities(self) -> None:
        for initial_disp in (-8, -4, -2, 0, 2, 4, 8):
            for val in range(256):
                word, next_disp = ref.tmds_encode_video_byte(val, initial_disp)
                decoded, dec_disp, disp_ok = ref.tmds_decode_video_word(word, initial_disp)
                self.assertEqual(decoded, val)
                self.assertEqual(dec_disp, next_disp)
                self.assertTrue(disp_ok)

    def test_bch_syndrome_tables_match_evip_rx_decode_rtl(self) -> None:
        rtl_path = _ROOT / "ip" / "video_pipeline_1_0" / "hdl" / "evip_rx_decode.sv"
        if not rtl_path.is_file():
            rtl_path = _HERE / "evip_rx_decode.sv"
        if not rtl_path.is_file():
            self.skipTest("evip_rx_decode.sv not staged alongside test")
        rtl_text = rtl_path.read_text(encoding="utf-8")

        def parse_lut(func_name: str) -> dict[int, int]:
            m = re.search(rf"function automatic \[\d+:0\] {func_name}.*?endfunction", rtl_text, re.S)
            self.assertIsNotNone(m, f"missing {func_name}")
            entries: dict[int, int] = {}
            for row in re.finditer(r"8'h([0-9a-fA-F]+):\s+" + func_name + r"\s*=\s*\d+'h([0-9a-fA-F]+);", m.group(0)):
                entries[int(row.group(1), 16)] = int(row.group(2), 16)
            return entries

        rtl_fix32 = parse_lut("fix32")
        rtl_fix64 = parse_lut("fix64")
        ref_fix32 = ref.build_single_bit_syndrome_table(32)
        ref_fix64 = ref.build_single_bit_syndrome_table(64)
        self.assertEqual(len(rtl_fix32), 32)
        self.assertEqual(len(rtl_fix64), 64)
        self.assertEqual(rtl_fix32, ref_fix32)
        self.assertEqual(rtl_fix64, ref_fix64)

        # Confirm two-bit header errors never collide with single-bit correction syndromes.
        for a in range(32):
            for b in range(a + 1, 32):
                s = ref.bch_syndrome((1 << a) | (1 << b), 32)
                self.assertNotIn(s, ref_fix32)

        # Confirm random two-bit subpacket errors never collide with fix64 single-bit syndromes.
        rng = random.Random(20261216)
        for _ in range(500):
            a, b = rng.sample(range(64), 2)
            s = ref.bch_syndrome((1 << a) | (1 << b), 64)
            self.assertNotIn(s, ref_fix64)

    def test_synthetic_hdmi_stream_audit(self) -> None:
        # Construct valid AVI InfoFrame (VIC 4, RGB) + ACR (48kHz @ 74.25 MHz -> N=6144, CTS=74250).
        avi_hdr = 0x0D0282
        avi_pb = [0] * 28
        avi_pb[1] = 0x10
        avi_pb[2] = 0x28  # 16:9 M=2, AFD=8
        avi_pb[4] = 4     # VIC 4
        avi_pb[0] = (-((avi_hdr & 0xFF) + ((avi_hdr >> 8) & 0xFF) + ((avi_hdr >> 16) & 0xFF) + sum(avi_pb[1:14]))) & 0xFF
        avi_subs = [sum(avi_pb[7 * s + k] << (8 * k) for k in range(7)) for s in range(4)]

        n_val, cts_val = 6144, 74250
        acr_sub = (
            (((cts_val >> 16) & 0xF) << 8)
            | (((cts_val >> 8) & 0xFF) << 16)
            | ((cts_val & 0xFF) << 24)
            | (((n_val >> 16) & 0xF) << 32)
            | (((n_val >> 8) & 0xFF) << 40)
            | ((n_val & 0xFF) << 48)
        )
        stream = make_data_island([(avi_hdr, avi_subs), (0x000001, [acr_sub] * 4)])
        rep = ref.decode_tmds_stream(stream, pixel_clock_hz=74_250_000, expected_audio_rate_hz=48_000)
        self.assertEqual(rep.errors, [])
        self.assertEqual(rep.data_islands, 1)
        self.assertEqual(rep.total_packets, 2)
        self.assertEqual(rep.avi_packets[0]["VIC"], 4)
        self.assertEqual(rep.acr_packets[0]["N"], 6144)
        self.assertEqual(rep.acr_packets[0]["CTS"], 74250)
        self.assertGreaterEqual(rep.ecp_count, 1)

    def test_control_period_hs_vs_mapping_and_color_roundtrip(self) -> None:
        # Ensure CONTROL_WORDS maps (hs, vs) consistently across Control Periods and Data Islands.
        for hs, vs in ((0, 0), (1, 0), (0, 1), (1, 1)):
            c0, c1, c2 = ref.encode_control_period(1, hs=hs, vs=vs)[0]
            self.assertEqual(ref.CONTROL_WORDS[c0], (vs, hs))
            self.assertEqual(ref.CONTROL_WORDS[c1], (0, 0))
            self.assertEqual(ref.CONTROL_WORDS[c2], (0, 0))

        # Round-trip BT.601/BT.709 YCbCr 4:4:4 Limited & Full plus DVI Full RGB through independent encoder/decoder.
        rgb_src = [(0, 0, 0), (255, 255, 255), (255, 0, 0), (0, 255, 0), (0, 0, 255)]
        for vic, bt709, full_range in ((2, False, False), (4, True, False), (16, True, True)):
            avi = ref.make_avi_infoframe_packet(
                y_format=2, colorimetry=(2 if bt709 else 1), quant_range=0, vic=vic, yq_range=(1 if full_range else 0)
            )
            ycc_wire = []
            for r, g, b in rgb_src:
                y, cb, cr = ref.itu_rgb_to_ycbcr(r, g, b, bt709=bt709, full_range=full_range)
                ycc_wire.append((cr, y, cb))
            stream = (
                ref.encode_control_period(32)
                + ref.encode_data_island([avi], ctrl_len=16)
                + ref.encode_video_period(ycc_wire, hdmi=True, ctrl_len=16)
                + ref.encode_control_period(32)
            )
            rep = ref.decode_tmds_stream(stream, pixel_clock_hz=74_250_000, expected_hdmi=True)
            self.assertEqual(rep.errors, [])
            self.assertEqual(rep.avi_packets[0]["VIC"], vic)
            self.assertEqual(rep.sample_pixels, ycc_wire)
            for (cr, y, cb), exp_rgb in zip(rep.sample_pixels, rgb_src):
                rr, rg, rb = ref.itu_ycbcr_to_rgb(y, cb, cr, bt709=bt709, full_range=full_range)
                self.assertLessEqual(max(abs(rr - exp_rgb[0]), abs(rg - exp_rgb[1]), abs(rb - exp_rgb[2])), 2)

        dvi_stream = ref.encode_control_period(16) + ref.encode_video_period(rgb_src, hdmi=False) + ref.encode_control_period(16)
        dvi_rep = ref.decode_tmds_stream(dvi_stream, pixel_clock_hz=25_169_492, expected_hdmi=False)
        self.assertEqual(dvi_rep.errors, [])
        self.assertEqual(dvi_rep.sample_pixels, rgb_src)


if __name__ == "__main__":
    unittest.main()
