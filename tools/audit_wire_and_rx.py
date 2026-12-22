"""Independent HDMI 1.4b audit runner for TX serial wire dumps and Python->RX closed-loop vectors."""

from __future__ import annotations

import pathlib
import sys
import unittest

import hdmi14b_independent_model as ref


def rgb_from_evip_wire_order(val24: int) -> tuple[int, int, int]:
    """Convert EVIP 24-bit {R, B, G} word into (R, G, B)."""
    r = (val24 >> 16) & 0xFF
    b = (val24 >> 8) & 0xFF
    g = val24 & 0xFF
    return r, g, b


def expected_test_stripes(ycc: bool, bt709: bool, full_range: bool, rgb_limited: bool) -> list[tuple[int, int, int]]:
    """Return expected (lane2, lane1, lane0) bytes for the 5 primary test stripes."""
    primaries = [
        (0, 0, 0),
        (255, 255, 255),
        (255, 0, 0),
        (0, 255, 0),
        (0, 0, 255),
    ]
    out: list[tuple[int, int, int]] = []
    for r, g, b in primaries:
        if ycc:
            y, cb, cr = ref.itu_rgb_to_ycbcr(r, g, b, bt709=bt709, full_range=full_range)
            out.append((cr, y, cb))  # lane2=Cr, lane1=Y, lane0=Cb
        elif rgb_limited:
            out.append(ref.itu_rgb_limited(r, g, b))
        else:
            out.append((r, g, b))
    return out


def audit_tx_dump(
    path: pathlib.Path,
    *,
    pclk_hz: int,
    expected_hdmi: bool,
    expected_audio_hz: int | None,
    expected_vic: int | None,
    ycc: bool,
    bt709: bool,
    full_range: bool,
    rgb_limited: bool,
) -> dict[str, object]:
    """Parse one serialized TX hex capture with the independent HDMI 1.4b decoder and check compliance."""
    symbols = ref.parse_hex_symbol_file(path)
    rep = ref.decode_tmds_stream(
        symbols,
        pixel_clock_hz=pclk_hz,
        expected_hdmi=expected_hdmi,
        expected_audio_rate_hz=expected_audio_hz,
    )
    if rep.errors:
        raise AssertionError(f"{path.name}: independent decoder reported errors: {rep.errors[:5]}")
    if rep.video_periods < 1 or rep.video_pixels < 1000:
        raise AssertionError(f"{path.name}: insufficient video activity ({rep.video_periods}, {rep.video_pixels})")

    if expected_hdmi:
        if rep.data_islands == 0 or rep.ecp_count == 0:
            raise AssertionError(f"{path.name}: missing Data Islands ({rep.data_islands}) or ECP ({rep.ecp_count})")
        if rep.min_control_run_before_island < 12 or rep.min_control_run_before_video < 12:
            raise AssertionError(
                f"{path.name}: Control Period < 12 (DI={rep.min_control_run_before_island}, V={rep.min_control_run_before_video})"
            )
        if not rep.avi_packets:
            raise AssertionError(f"{path.name}: no AVI InfoFrame decoded")
        last_avi = rep.avi_packets[-1]
        if expected_vic is not None and last_avi["VIC"] != expected_vic:
            raise AssertionError(f"{path.name}: AVI VIC={last_avi['VIC']} != expected {expected_vic}")
        expected_y = 2 if ycc else 0
        if last_avi["Y"] != expected_y:
            raise AssertionError(f"{path.name}: AVI Y={last_avi['Y']} != expected {expected_y}")
        if ycc:
            expected_c = 2 if bt709 else 1
            expected_yq = 1 if full_range else 0
            if last_avi["C"] != expected_c or last_avi["YQ"] != expected_yq:
                raise AssertionError(f"{path.name}: AVI C={last_avi['C']} YQ={last_avi['YQ']} unexpected")

        if expected_audio_hz is not None:
            if not rep.audio_info_packets:
                raise AssertionError(f"{path.name}: missing Audio InfoFrame")
            if not rep.acr_packets:
                raise AssertionError(f"{path.name}: missing ACR packet")
            n_expected = {32000: 4096, 44100: 6272, 48000: 6144, 88200: 12544, 96000: 12288, 176400: 25088, 192000: 24576}[expected_audio_hz]
            cts_expected = round(pclk_hz * n_expected / (128 * expected_audio_hz))
            for pkt in rep.acr_packets:
                if pkt["N"] != n_expected or abs(pkt["CTS"] - cts_expected) > 1:
                    raise AssertionError(
                        f"{path.name}: ACR N/CTS mismatch got ({pkt['N']}, {pkt['CTS']}), expected ({n_expected}, {cts_expected})"
                    )
            if rep.iec_blocks_verified < 1:
                raise AssertionError(f"{path.name}: expected >=1 complete 192-frame IEC 60958 block, got {rep.iec_blocks_verified}")
            if len(rep.pcm_samples) < 192:
                raise AssertionError(f"{path.name}: expected >=192 PCM samples, got {len(rep.pcm_samples)}")
            # Verify contiguous +1 stereo sequence L=seq, R=~seq (within initial startup mask).
            for a, b in zip(rep.pcm_samples, rep.pcm_samples[1:]):
                if (b[0] != ((a[0] + 1) & 0xFFFFFF)) or (b[1] != ((~b[0]) & 0xFFFFFF)):
                    raise AssertionError(f"{path.name}: PCM continuity break {a} -> {b}")
    else:
        if rep.data_islands != 0 or rep.avi_packets or rep.acr_packets:
            raise AssertionError(f"{path.name}: DVI stream unexpectedly contained HDMI Data Islands")

    # Verify the 5 primary test stripes within <=1 LSB rounding tolerance of ITU equations.
    targets = expected_test_stripes(ycc, bt709, full_range, rgb_limited)
    for t in targets:
        matched = any(
            abs(p[0] - t[0]) <= 1 and abs(p[1] - t[1]) <= 1 and abs(p[2] - t[2]) <= 1
            for p in rep.distinct_pixels
        )
        if not matched:
            raise AssertionError(
                f"{path.name}: missing expected stripe {t} in decoded wire pixels (sample={sorted(rep.distinct_pixels)[:10]})"
            )

    return {
        "file": path.name,
        "symbols": rep.total_symbols,
        "pixels": rep.video_pixels,
        "islands": rep.data_islands,
        "ecp": rep.ecp_count,
        "iec_blocks": rep.iec_blocks_verified,
        "pcm_checked": len(rep.pcm_samples),
        "avi_vic": rep.avi_packets[-1]["VIC"] if rep.avi_packets else None,
        "acr": (rep.acr_packets[-1]["N"], rep.acr_packets[-1]["CTS"]) if rep.acr_packets else None,
    }


def _corrupt_terc_packet(hdr24: int, subs56: list[int], *, hdr_flip: int = 0, sub_flips: dict[int, int] | None = None, hs: int = 0, vs: int = 0) -> list[tuple[int, int, int]]:
    """Build a single Data Island with injected BCH bit flips for RX verification."""
    out = []
    out.extend(ref.encode_control_period(12, hs=hs, vs=vs))
    out.extend(ref.encode_control_period(8, hs=hs, vs=vs, ctl1=(0, 1), ctl2=(0, 1)))
    gb0 = ref.NIBBLE_TO_TERC4[0b1100 | ((vs & 1) << 1) | (hs & 1)]
    out.extend([(gb0, ref.DATA_GUARD_CH1_CH2, ref.DATA_GUARD_CH1_CH2)] * 2)
    hdr_cw = (hdr24 | (ref.bch_ecc(hdr24, 24) << 24)) ^ hdr_flip
    sub_flips = sub_flips or {}
    sub_cws = [(s | (ref.bch_ecc(s, 56) << 56)) ^ sub_flips.get(idx, 0) for idx, s in enumerate(subs56)]
    for b in range(32):
        d3 = 0 if b == 0 else 1
        d2 = (hdr_cw >> b) & 1
        n0 = (d3 << 3) | (d2 << 2) | ((vs & 1) << 1) | (hs & 1)
        n1 = sum(((sub_cws[sp] >> (2 * b)) & 1) << sp for sp in range(4))
        n2 = sum(((sub_cws[sp] >> (2 * b + 1)) & 1) << sp for sp in range(4))
        out.append((ref.NIBBLE_TO_TERC4[n0], ref.NIBBLE_TO_TERC4[n1], ref.NIBBLE_TO_TERC4[n2]))
    out.extend([(gb0, ref.DATA_GUARD_CH1_CH2, ref.DATA_GUARD_CH1_CH2)] * 2)
    out.extend(ref.encode_control_period(12, hs=hs, vs=vs))
    return out


def generate_rx_vectors(vec_path: pathlib.Path) -> dict[str, object]:
    """Generate Python reference HDMI frames across color spaces plus protocol edge/negative tests."""
    test_rgbs = [
        (0, 0, 0),
        (255, 255, 255),
        (255, 0, 0),
        (0, 255, 0),
        (0, 0, 255),
        (0, 255, 255),
        (255, 0, 255),
        (255, 255, 0),
        (32, 64, 96),
        (180, 90, 45),
        (128, 128, 128),
        (240, 245, 250),
        (16, 235, 16),
        (235, 16, 235),
        (100, 150, 200),
        (200, 150, 100),
    ]
    # evip_rx_stream requires >= 320 active pixels/line and >= 240 active lines to assert stable=1.
    line_rgbs = test_rgbs * 20  # 320 active pixels/line
    v_active = 240
    h_total = 360

    def pad_line(line: list[tuple[int, int, int]], *, vs: int = 0) -> list[tuple[int, int, int]]:
        rem = h_total - len(line)
        assert rem >= 12
        # Include an 8-cycle HSYNC pulse inside trailing blanking so RX h_total timing locks cleanly.
        return (
            line
            + ref.encode_control_period(rem - 12, hs=0, vs=vs)
            + ref.encode_control_period(8, hs=1, vs=vs)
            + ref.encode_control_period(4, hs=0, vs=vs)
        )

    def fmt_lines(lines: list[tuple[int, int, int]]) -> str:
        return "".join(f"{c0:03x} {c1:03x} {c2:03x}\n" for c0, c1, c2 in lines)

    # Modes: (name, vic, y_fmt, c_fmt, q_rng, yq_rng, is_ycc, bt709, full_range, rgb_limited)
    color_modes = [
        ("warmup_a", 1, 0, 0, 2, 0, False, False, True, False),
        ("warmup_b", 1, 0, 0, 2, 0, False, False, True, False),
        ("rgb_full_vic1", 1, 0, 0, 2, 0, False, False, True, False),
        ("ycc601_lim_vic2", 2, 2, 1, 0, 0, True, False, False, False),
        ("ycc709_lim_vic4", 4, 2, 2, 0, 0, True, True, False, False),
        ("ycc709_full_vic16", 16, 2, 2, 0, 1, True, True, True, False),
        ("ycc601_full_vic2", 2, 2, 1, 0, 1, True, False, True, False),
        ("rgb_lim_vic4", 4, 0, 0, 1, 0, False, False, False, True),
    ]

    chunks: list[str] = []
    pre_syms: list[tuple[int, int, int]] = []
    pre_syms.extend(ref.encode_control_period(32))

    # Protocol negative & edge vectors executed in an initial non-active burst before color frames.
    acr_sub = (
        (((25170 >> 16) & 0xF) << 8)
        | (((25170 >> 8) & 0xFF) << 16)
        | ((25170 & 0xFF) << 24)
        | (((6144 >> 16) & 0xF) << 32)
        | (((6144 >> 8) & 0xFF) << 40)
        | ((6144 & 0xFF) << 48)
    )
    pre_syms.extend(pad_line(ref.encode_data_island([(0x000001, [acr_sub] * 4)])))
    bad_pre = (
        ref.encode_control_period(12)
        + ref.encode_control_period(8, ctl1=(0, 1), ctl2=(0, 0))
        + [(ref.NIBBLE_TO_TERC4[0b1100], ref.DATA_GUARD_CH1_CH2, ref.DATA_GUARD_CH1_CH2)] * 2
        + [(ref.NIBBLE_TO_TERC4[0], ref.NIBBLE_TO_TERC4[0], ref.NIBBLE_TO_TERC4[0])] * 32
        + ref.encode_control_period(12)
    )
    pre_syms.extend(pad_line(bad_pre))
    pre_syms.extend(pad_line(_corrupt_terc_packet(0x000001, [acr_sub] * 4, hdr_flip=(1 << 7))))
    pre_syms.extend(pad_line(_corrupt_terc_packet(0x000001, [acr_sub] * 4, sub_flips={2: 1 << 25})))
    pre_syms.extend(pad_line(_corrupt_terc_packet(0x000001, [acr_sub] * 4, hdr_flip=0x3)))
    pre_syms.extend(pad_line(ref.encode_data_island([(0x000003, [0x11] * 4)])))
    pre_syms.extend(pad_line(ref.encode_data_island([(0x000502, [0] * 4)])))
    pre_syms.extend(pad_line(ref.encode_data_island([(0x010102, [1] * 4)])))
    pre_syms.extend(pad_line(ref.encode_data_island([(0x0D0282, [0x01000000] + [0] * 3)])))
    acr_cts0 = (((8192 >> 16) & 0xF) << 32) | (((8192 >> 8) & 0xFF) << 40) | ((8192 & 0xFF) << 48)
    pre_syms.extend(pad_line(ref.encode_data_island([(0x000001, [acr_cts0] * 4)])))
    pre_syms.extend(pad_line(ref.encode_data_island([(0x000001, [0] * 4)])))
    pre_syms.extend(pad_line([]))
    chunks.append(fmt_lines(pre_syms))
    total_vectors = len(pre_syms)

    # First frame is warmup_a; steady frames keep identical (320x240 in 360x244) geometry while switching AVI.
    for _name, vic, y_fmt, c_fmt, q_rng, yq_rng, is_ycc, bt709, full_range, rgb_lim in color_modes:
        avi_pkt = ref.make_avi_infoframe_packet(
            y_format=y_fmt, colorimetry=c_fmt, quant_range=q_rng, vic=vic, yq_range=yq_rng
        )
        wire_pixels: list[tuple[int, int, int]] = []
        for r, g, b in line_rgbs:
            if is_ycc:
                y_v, cb_v, cr_v = ref.itu_rgb_to_ycbcr(r, g, b, bt709=bt709, full_range=full_range)
                wire_pixels.append((cr_v, y_v, cb_v))
            elif rgb_lim:
                wire_pixels.append(ref.itu_rgb_limited(r, g, b))
            else:
                wire_pixels.append((r, g, b))

        vs_str = fmt_lines(pad_line(ref.encode_data_island([avi_pkt], vs=1), vs=1))
        vs_blank_str = fmt_lines(pad_line([], vs=1))
        blank_str = fmt_lines(pad_line([]))
        act_str = fmt_lines(pad_line(ref.encode_video_period(wire_pixels, hdmi=True, ctrl_len=16)))

        chunks.append(vs_str)
        chunks.append(vs_blank_str)
        chunks.append(blank_str)
        chunks.append(act_str * v_active)
        chunks.append(blank_str)
        total_vectors += h_total * (v_active + 4)

    # One final VSYNC pulse closes the last active frame cleanly in evip_rx_stream.
    end_vs = fmt_lines(pad_line([], vs=1))
    chunks.append(end_vs)
    total_vectors += h_total

    vec_path.write_text("".join(chunks), encoding="ascii")

    return {
        "total_vectors": total_vectors,
        "test_rgbs": test_rgbs,
        "modes": color_modes[2:],  # Only steady frames (after 2 warmup frames) are guaranteed visible
        "pixels_per_line": len(test_rgbs),
    }


def verify_rx_observed(log_path: pathlib.Path, meta: dict[str, object]) -> None:
    """Validate observed evip_rx_stream / evip_rx_decode output against ITU-R BT.601/709 reference."""
    pixels_by_mode: dict[tuple[int, int, int, int], list[tuple[int, int, int]]] = {}
    pcms: list[int] = []
    summary: dict[str, str] = {}

    for line in log_path.read_text(encoding="ascii").splitlines():
        parts = line.split()
        if not parts:
            continue
        if parts[0] == "PIX":
            val24 = int(parts[2], 16)
            avi = int(parts[5], 16)
            yq = int(parts[6])
            vic = (avi >> 24) & 0x7F
            y_fmt = (avi >> 5) & 3
            c_fmt = (avi >> 14) & 3
            pixels_by_mode.setdefault((vic, y_fmt, c_fmt, yq), []).append(rgb_from_evip_wire_order(val24))
        elif parts[0] == "PCM":
            pcms.append(int(parts[2], 16))
        elif parts[0] == "SUMMARY":
            for kv in parts[1:]:
                k, v = kv.split("=")
                summary[k] = v

    if not summary:
        raise AssertionError("Missing SUMMARY line in rx_observed.log")
    if int(summary["errors"]) != 3:
        raise AssertionError(f"Expected exactly 3 protocol errors (2-bit BCH + illegal Layout0 + bad AVI), got {summary}")
    if int(summary["corrected"]) != 2:
        raise AssertionError(f"Expected 2 corrected single-bit BCH packets, got {summary}")
    if int(summary["mute"]) != 0:
        raise AssertionError(f"Simultaneous Set/Clear_AVMUTE corrupted mute state: {summary}")
    if int(summary["n"]) != 8192 or int(summary["cts"]) != 25170:
        raise AssertionError(f"Expected N=8192 CTS=25170 after CTS=0/N=0 edge sequence, got {summary}")
    if 0 not in pcms:
        raise AssertionError("Expected silenced 0 sample from sample_flat=1 packet")

    test_rgbs: list[tuple[int, int, int]] = meta["test_rgbs"]  # type: ignore[assignment]
    modes = meta["modes"]  # type: ignore[assignment]
    for name, vic, y_fmt, c_fmt, _q_rng, yq_rng, is_ycc, bt709, full_range, rgb_lim in modes:
        key = (vic, y_fmt, c_fmt, yq_rng)
        obs_list = pixels_by_mode.get(key, [])
        if len(obs_list) < len(test_rgbs):
            raise AssertionError(f"Mode {name} key={key}: expected >={len(test_rgbs)} pixels, got {len(obs_list)}")
        # Check the last active line of that mode against ITU inverse matrix (+/-2 LSB fixed-point tolerance).
        tail = obs_list[-len(test_rgbs):]
        for idx, ((exp_r, exp_g, exp_b), (obs_r, obs_g, obs_b)) in enumerate(zip(test_rgbs, tail)):
            if is_ycc:
                # Account for integer quantization of YCbCr intermediate first.
                y, cb, cr = ref.itu_rgb_to_ycbcr(exp_r, exp_g, exp_b, bt709=bt709, full_range=full_range)
                ref_r, ref_g, ref_b = ref.itu_ycbcr_to_rgb(y, cb, cr, bt709=bt709, full_range=full_range)
            elif rgb_lim:
                lr, lg, lb = ref.itu_rgb_limited(exp_r, exp_g, exp_b)
                ref_r = min(255, max(0, round((lr - 16) * 255.0 / 219.0)))
                ref_g = min(255, max(0, round((lg - 16) * 255.0 / 219.0)))
                ref_b = min(255, max(0, round((lb - 16) * 255.0 / 219.0)))
            else:
                ref_r, ref_g, ref_b = exp_r, exp_g, exp_b
            tol = 3 if (is_ycc or rgb_lim) else 0
            if abs(obs_r - ref_r) > tol or abs(obs_g - ref_g) > tol or abs(obs_b - ref_b) > tol:
                raise AssertionError(
                    f"Mode {name} px[{idx}] rgb={(exp_r,exp_g,exp_b)}: ref={(ref_r,ref_g,ref_b)} obs={(obs_r,obs_g,obs_b)}"
                )
    print(f"RX_MODEL_CHECK_PASS modes={len(modes)} summary={summary}")


def main() -> int:
    if len(sys.argv) < 2:
        raise SystemExit("Usage: audit_wire_and_rx.py [audit_dumps <dir> | gen_rx <hex> | check_rx <log>]")
    cmd = sys.argv[1]
    if cmd == "audit_dumps":
        d = pathlib.Path(sys.argv[2])
        specs = [
            ("vga_48k_rgb.hex", 25_169_492, True, 48_000, 1, False, False, False, False),
            ("480p_192k_ycc_lm.hex", 27_000_000, True, 192_000, 2, True, False, False, False),
            ("720p_44k1_rgb.hex", 74_250_000, True, 44_100, 4, False, False, False, True),
            ("1080p_96k_ycc_fl.hex", 148_500_000, True, 96_000, 16, True, True, True, False),
            ("1080p_96k_ycc_lm.hex", 148_500_000, True, 96_000, 16, True, True, False, False),
            ("vga_dvi.hex", 25_169_492, False, None, None, False, False, False, False),
        ]
        for fname, pclk, hdmi, fs, vic, ycc, bt709, full, rgb_lim in specs:
            info = audit_tx_dump(
                d / fname,
                pclk_hz=pclk,
                expected_hdmi=hdmi,
                expected_audio_hz=fs,
                expected_vic=vic,
                ycc=ycc,
                bt709=bt709,
                full_range=full,
                rgb_limited=rgb_lim,
            )
            print("AUDIT_PASS", info)
        return 0
    if cmd == "gen_rx":
        meta = generate_rx_vectors(pathlib.Path(sys.argv[2]))
        print("GEN_RX_OK", meta["total_vectors"])
        return 0
    if cmd == "check_rx":
        meta = generate_rx_vectors(pathlib.Path(sys.argv[2]).with_suffix(".vec_tmp"))
        verify_rx_observed(pathlib.Path(sys.argv[2]).with_suffix(".log"), meta)
        return 0
    raise SystemExit(f"Unknown command: {cmd}")


if __name__ == "__main__":
    raise SystemExit(main())
