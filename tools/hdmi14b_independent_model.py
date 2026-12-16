"""Independent HDMI 1.4b digital reference decoder, ECC verifier, and color model.

Implemented strictly from HDMI Specification 1.4b without sharing constants,
lookup tables, or encoding/decoding helpers with EmbeddedVideoIP RTL or tools.
"""

from __future__ import annotations

from dataclasses import dataclass, field
import math
import pathlib
from typing import Iterable


# HDMI 1.4b Table 5-3: Control character 10-bit words mapped to (C1, C0).
CONTROL_WORDS: dict[int, tuple[int, int]] = {
    0b1101010100: (0, 0),  # 0x354
    0b0010101011: (0, 1),  # 0x0AB
    0b0101010100: (1, 0),  # 0x154
    0b1010101011: (1, 1),  # 0x2AB
}

# HDMI 1.4b Table 5-4: TERC4 10-bit words mapped to 4-bit data nibble [D3:D0].
TERC4_WORDS: dict[int, int] = {
    0b1010011100: 0x0,
    0b1001100011: 0x1,
    0b1011100100: 0x2,
    0b1011100010: 0x3,
    0b0101110001: 0x4,
    0b0100011110: 0x5,
    0b0110001110: 0x6,
    0b0100111100: 0x7,
    0b1011001100: 0x8,
    0b0100111001: 0x9,
    0b0110011100: 0xA,
    0b1011000110: 0xB,
    0b1010001110: 0xC,
    0b1001110001: 0xD,
    0b0101100011: 0xE,
    0b1011000011: 0xF,
}
NIBBLE_TO_TERC4: dict[int, int] = {v: k for k, v in TERC4_WORDS.items()}

# HDMI 1.4b Section 5.2.2.1 & 5.2.3.1 Guard Band 10-bit symbols.
VIDEO_GUARD_CH0_CH2 = 0b1011001100  # 0x2CC
VIDEO_GUARD_CH1 = 0b0100110011      # 0x133
DATA_GUARD_CH1_CH2 = 0b0100110011   # 0x133

def iec_nibble_from_bits(b0: int, b1: int, b2: int, b3: int) -> int:
    """Pack 4 LSB-first channel-status bits (e.g. bits 24..27) into integer."""
    return (b0 & 1) | ((b1 & 1) << 1) | ((b2 & 1) << 2) | ((b3 & 1) << 3)


# Indexed by (bit27<<3 | bit26<<2 | bit25<<1 | bit24) per HDMI 1.4b Table 7-4.
IEC_FS_CODE_TO_HZ: dict[int, int] = {
    0x3: 32_000,
    0x0: 44_100,
    0x2: 48_000,
    0x8: 88_200,
    0xA: 96_000,
    0xC: 176_400,
    0xE: 192_000,
}

# Indexed by (bit39<<3 | bit38<<2 | bit37<<1 | bit36) per IEC 60958-3 (bit36 is LSB).
IEC_ORIG_FS_CODE_TO_HZ: dict[int, int] = {
    0xC: 32_000,
    0xF: 44_100,
    0xD: 48_000,
    0x7: 88_200,
    0x5: 96_000,
    0x3: 176_400,
    0x1: 192_000,
}


def tmds_encode_video_byte(data: int, disparity: int) -> tuple[int, int]:
    """Encode an 8-bit video channel byte per DVI 1.0 Figure 3-5 / HDMI 1.4b 5.4.4.1."""
    assert 0 <= data <= 0xFF
    n1_d = data.bit_count()
    use_xnor = (n1_d > 4) or (n1_d == 4 and (data & 1) == 0)
    q_m = [0] * 9
    q_m[0] = data & 1
    for i in range(1, 8):
        bit = (data >> i) & 1
        q_m[i] = (1 - (q_m[i - 1] ^ bit)) if use_xnor else (q_m[i - 1] ^ bit)
    q_m[8] = 0 if use_xnor else 1

    n1_q = sum(q_m[:8])
    n0_q = 8 - n1_q
    q_m_byte = sum(b << i for i, b in enumerate(q_m[:8]))

    if disparity == 0 or n1_q == 4:
        invert = (q_m[8] == 0)
        word = ((1 if invert else 0) << 9) | (q_m[8] << 8) | ((q_m_byte ^ 0xFF) if invert else q_m_byte)
        if q_m[8] == 0:
            new_disp = disparity + (n0_q - n1_q)
        else:
            new_disp = disparity + (n1_q - n0_q)
    elif (disparity > 0 and n1_q > 4) or (disparity < 0 and n1_q < 4):
        word = (1 << 9) | (q_m[8] << 8) | (q_m_byte ^ 0xFF)
        new_disp = disparity + 2 * q_m[8] + (n0_q - n1_q)
    else:
        word = (0 << 9) | (q_m[8] << 8) | q_m_byte
        new_disp = disparity - 2 * (1 - q_m[8]) + (n1_q - n0_q)
    return word, new_disp


def tmds_decode_video_word(word10: int, disparity: int) -> tuple[int, int, bool]:
    """Decode a 10-bit video TMDS symbol and verify running disparity polarity.

    Returns (byte_value, next_disparity, disparity_ok).
    """
    b9 = (word10 >> 9) & 1
    b8 = (word10 >> 8) & 1
    low8 = word10 & 0xFF
    q_m_low = low8 ^ (0xFF if b9 else 0x00)
    n1_q = q_m_low.bit_count()

    if disparity == 0 or n1_q == 4:
        expected_b9 = 1 - b8
    elif (disparity > 0 and n1_q > 4) or (disparity < 0 and n1_q < 4):
        expected_b9 = 1
    else:
        expected_b9 = 0

    disparity_ok = (b9 == expected_b9)
    n1_word = word10.bit_count()
    next_disparity = disparity + (2 * n1_word - 10)

    out = [0] * 8
    out[0] = q_m_low & 1
    xor_flag = (b8 == 1)
    for i in range(1, 8):
        cur = (q_m_low >> i) & 1
        prev = (q_m_low >> (i - 1)) & 1
        out[i] = (cur ^ prev) if xor_flag else (1 - (cur ^ prev))
    byte_val = sum(b << i for i, b in enumerate(out))
    return byte_val, next_disparity, disparity_ok


def bch_ecc(data_int: int, data_bits: int) -> int:
    """Compute 8-bit BCH ECC over data_bits LSB-first using G(x) = 1 + x^6 + x^7 + x^8."""
    # LFSR representation of G(x) = 1 + x^6 + x^7 + x^8 with serial LSB-first shift:
    # polynomial taps at x^0, x^6, x^7 correspond to right-shifted mask 0x83.
    rem = 0
    for i in range(data_bits):
        fb = (rem ^ (data_int >> i)) & 1
        rem = (rem >> 1) ^ (0x83 if fb else 0)
    return rem


def bch_syndrome(word_int: int, total_bits: int) -> int:
    """Compute BCH syndrome for a total_bits codeword (data || 8-bit ECC)."""
    data_bits = total_bits - 8
    expected_ecc = bch_ecc(word_int & ((1 << data_bits) - 1), data_bits)
    received_ecc = (word_int >> data_bits) & 0xFF
    return expected_ecc ^ received_ecc


def build_single_bit_syndrome_table(total_bits: int) -> dict[int, int]:
    """Return syndrome -> bit_mask mapping for all single-bit positions."""
    table: dict[int, int] = {}
    for bit_idx in range(total_bits):
        s = bch_syndrome(1 << bit_idx, total_bits)
        assert s != 0, f"zero syndrome at bit {bit_idx}"
        assert s not in table, f"syndrome collision at bit {bit_idx}"
        table[s] = 1 << bit_idx
    return table


def itu_rgb_to_ycbcr(r: int, g: int, b: int, *, bt709: bool, full_range: bool) -> tuple[int, int, int]:
    """Floating-point ITU-R BT.601 / BT.709 reference conversion (returns Y, Cb, Cr)."""
    if bt709:
        kr, kg, kb = 0.2126, 0.7152, 0.0722
    else:
        kr, kg, kb = 0.299, 0.587, 0.114
    y_norm = kr * r + kg * g + kb * b
    cb_norm = (b - y_norm) / (2.0 * (1.0 - kb))
    cr_norm = (r - y_norm) / (2.0 * (1.0 - kr))
    if full_range:
        y = min(255, max(0, round(y_norm)))
        cb = min(255, max(0, round(cb_norm + 128.0)))
        cr = min(255, max(0, round(cr_norm + 128.0)))
    else:
        y = min(235, max(16, round(16.0 + (219.0 / 255.0) * y_norm)))
        cb = min(240, max(16, round(128.0 + (224.0 / 255.0) * cb_norm)))
        cr = min(240, max(16, round(128.0 + (224.0 / 255.0) * cr_norm)))
    return y, cb, cr


def itu_ycbcr_to_rgb(y: int, cb: int, cr: int, *, bt709: bool, full_range: bool) -> tuple[int, int, int]:
    """Floating-point ITU-R BT.601 / BT.709 inverse matrix (returns R, G, B)."""
    if bt709:
        kr, kg, kb = 0.2126, 0.7152, 0.0722
    else:
        kr, kg, kb = 0.299, 0.587, 0.114
    if full_range:
        yf = float(y)
        cbf = float(cb) - 128.0
        crf = float(cr) - 128.0
    else:
        yf = (255.0 / 219.0) * (float(y) - 16.0)
        cbf = (255.0 / 224.0) * (float(cb) - 128.0)
        crf = (255.0 / 224.0) * (float(cr) - 128.0)
    r = yf + 2.0 * (1.0 - kr) * crf
    b = yf + 2.0 * (1.0 - kb) * cbf
    g = yf - (2.0 * kb * (1.0 - kb) / kg) * cbf - (2.0 * kr * (1.0 - kr) / kg) * crf
    return (
        min(255, max(0, round(r))),
        min(255, max(0, round(g))),
        min(255, max(0, round(b))),
    )


@dataclass
class AuditReport:
    pixel_clock_hz: int
    total_symbols: int = 0
    control_symbols: int = 0
    video_periods: int = 0
    video_pixels: int = 0
    data_islands: int = 0
    total_packets: int = 0
    avi_packets: list[dict[str, int]] = field(default_factory=list)
    audio_info_packets: list[dict[str, int]] = field(default_factory=list)
    acr_packets: list[dict[str, int]] = field(default_factory=list)
    audio_sample_packets: int = 0
    audio_samples_decoded: int = 0
    iec_blocks_verified: int = 0
    iec_fs_codes_seen: set[int] = field(default_factory=set)
    iec_orig_fs_codes_seen: set[int] = field(default_factory=set)
    iec_word_lengths_seen: set[int] = field(default_factory=set)
    ecp_count: int = 0
    max_ecp_gap_cycles: int = 0
    min_control_run_before_island: int = 10**9
    min_control_run_before_video: int = 10**9
    frame_active_pixels: list[int] = field(default_factory=list)
    distinct_pixels: set[tuple[int, int, int]] = field(default_factory=set)
    sample_pixels: list[tuple[int, int, int]] = field(default_factory=list)
    pcm_samples: list[tuple[int, int]] = field(default_factory=list)
    errors: list[str] = field(default_factory=list)


def decode_tmds_stream(
    symbols: Iterable[tuple[int, int, int]],
    *,
    pixel_clock_hz: int,
    expected_hdmi: bool = True,
    expected_audio_rate_hz: int | None = None,
) -> AuditReport:
    """Independently decode a 3-lane 10-bit TMDS stream and audit HDMI 1.4b compliance."""
    report = AuditReport(pixel_clock_hz=pixel_clock_hz)
    state = "INIT"
    pre_kind: str | None = None
    pre_count = 0
    guard_count = 0
    plain_ctrl_run = 0
    total_ctrl_run = 0
    plain_ecp_run = 0
    last_ecp_tick = 0
    disp = [0, 0, 0]
    pkt_bit = 0
    island_pkts = 0
    hdr_bits = 0
    sub_bits = [0, 0, 0, 0]
    cur_frame_pixels = 0
    prev_vs = 0
    iec_active = False
    iec_idx = 0
    iec_c_left: list[int] = []
    iec_c_right: list[int] = []

    def fail(msg: str) -> None:
        if len(report.errors) < 32:
            report.errors.append(f"tick={report.total_symbols}: {msg}")

    def handle_packet() -> None:
        report.total_packets += 1
        if bch_syndrome(hdr_bits, 32) != 0:
            fail(f"Header BCH syndrome nonzero: hdr=0x{hdr_bits:08x}")
            return
        for s_idx in range(4):
            if bch_syndrome(sub_bits[s_idx], 64) != 0:
                fail(f"Subpacket {s_idx} BCH syndrome nonzero")
                return
        hb0 = hdr_bits & 0xFF
        hb1 = (hdr_bits >> 8) & 0xFF
        hb2 = (hdr_bits >> 16) & 0xFF
        pb = [[(sub_bits[s] >> (8 * b)) & 0xFF for b in range(7)] for s in range(4)]

        if hb0 == 0x82:
            if hb1 != 2 or hb2 != 13:
                fail(f"AVI version/len invalid: ver={hb1} len={hb2}")
                return
            flat_bytes = [hb0, hb1, hb2] + [pb[i // 7][i % 7] for i in range(14)]
            if (sum(flat_bytes) & 0xFF) != 0:
                fail("AVI checksum invalid")
                return
            report.avi_packets.append({
                "tick": report.total_symbols,
                "Y": (pb[0][1] >> 5) & 3,
                "A0": (pb[0][1] >> 4) & 1,
                "C": (pb[0][2] >> 6) & 3,
                "M": (pb[0][2] >> 4) & 3,
                "Q": (pb[0][3] >> 2) & 3,
                "VIC": pb[0][4] & 0x7F,
                "YQ": (pb[0][5] >> 6) & 3,
                "PR": pb[0][5] & 0x0F,
            })
        elif hb0 == 0x84:
            if hb1 != 1 or hb2 != 10:
                fail(f"Audio InfoFrame version/len invalid: ver={hb1} len={hb2}")
                return
            flat_bytes = [hb0, hb1, hb2] + [pb[i // 7][i % 7] for i in range(11)]
            if (sum(flat_bytes) & 0xFF) != 0:
                fail("Audio InfoFrame checksum invalid")
                return
            report.audio_info_packets.append({
                "tick": report.total_symbols,
                "CC": pb[0][1] & 7,
                "CT": (pb[0][1] >> 4) & 0xF,
                "SS": pb[0][2] & 3,
                "SF": (pb[0][2] >> 2) & 7,
                "CA": pb[0][4],
            })
        elif hb0 == 0x01:
            if hb1 != 0 or hb2 != 0:
                fail(f"ACR reserved header bytes nonzero: hb1={hb1} hb2={hb2}")
                return
            if any(sub_bits[k] != sub_bits[0] for k in range(1, 4)):
                fail("ACR subpackets not identical")
                return
            s0 = pb[0]
            cts_val = ((s0[1] & 0xF) << 16) | (s0[2] << 8) | s0[3]
            n_val = ((s0[4] & 0xF) << 16) | (s0[5] << 8) | s0[6]
            if n_val == 0:
                fail("ACR N=0")
            if expected_audio_rate_hz is not None:
                n_min = math.ceil(128 * expected_audio_rate_hz / 1500)
                n_max = math.floor(128 * expected_audio_rate_hz / 300)
                if not (n_min <= n_val <= n_max):
                    fail(f"ACR N={n_val} outside HDMI 7.2.1 range [{n_min}, {n_max}]")
            report.acr_packets.append({"tick": report.total_symbols, "N": n_val, "CTS": cts_val})
        elif hb0 == 0x02:
            report.audio_sample_packets += 1
            layout = (hb1 >> 4) & 1
            sample_present = hb1 & 0xF
            if layout == 0 and sample_present not in (0, 1, 3, 7, 0xF):
                fail(f"Illegal Layout 0 sample_present={sample_present:04b}")
                return
            sample_flat = hb2 & 0xF
            b_flags = (hb2 >> 4) & 0xF
            nonlocal iec_active, iec_idx, iec_c_left, iec_c_right
            for sp in range(4):
                if (sample_present >> sp) & 1:
                    report.audio_samples_decoded += 1
                    b_bit = (b_flags >> sp) & 1
                    f_bit = (sample_flat >> sp) & 1
                    if b_bit:
                        if iec_active and iec_idx != 192:
                            fail(f"IEC 60958 B-bit reset early at frame {iec_idx}")
                        iec_active = True
                        iec_idx = 0
                        iec_c_left = []
                        iec_c_right = []
                    sb = sub_bits[sp] & ((1 << 56) - 1)
                    left_24 = sb & 0xFFFFFF
                    right_24 = (sb >> 24) & 0xFFFFFF
                    vl = (sb >> 48) & 1
                    ul = (sb >> 49) & 1
                    cl = (sb >> 50) & 1
                    pl = (sb >> 51) & 1
                    vr = (sb >> 52) & 1
                    ur = (sb >> 53) & 1
                    cr = (sb >> 54) & 1
                    pr = (sb >> 55) & 1
                    if not f_bit:
                        if (left_24.bit_count() + vl + ul + cl + pl) & 1:
                            fail(f"Left IEC 60958 parity error sp={sp}")
                        if (right_24.bit_count() + vr + ur + cr + pr) & 1:
                            fail(f"Right IEC 60958 parity error sp={sp}")
                        if not vl and not vr and len(report.pcm_samples) < 512:
                            report.pcm_samples.append((left_24, right_24))
                    if iec_active:
                        iec_c_left.append(cl)
                        iec_c_right.append(cr)
                        iec_idx += 1
                        if iec_idx == 192:
                            if iec_c_left[:20] != iec_c_right[:20] or iec_c_left[24:] != iec_c_right[24:]:
                                fail("Left and right IEC 60958 channel status differ except channel number")
                            ch_l = iec_nibble_from_bits(*iec_c_left[20:24])
                            ch_r = iec_nibble_from_bits(*iec_c_right[20:24])
                            if not ((ch_l == 1 and ch_r == 2) or (ch_l == 0 and ch_r == 0)):
                                fail(f"IEC 60958 channel numbers invalid: L={ch_l} R={ch_r}")
                            if iec_c_left[0] != 0 or iec_c_left[1] != 0:
                                fail(f"IEC 60958 consumer/LPCM header invalid: c0={iec_c_left[0]} c1={iec_c_left[1]}")
                            # Verify consumer mode (bit 0=0), LPCM (bit 1=0), Fs bits 24..27, word len 32..35.
                            fs_code = iec_nibble_from_bits(*iec_c_left[24:28])
                            orig_fs = iec_nibble_from_bits(*iec_c_left[36:40])
                            wl_code = iec_nibble_from_bits(*iec_c_left[32:36])
                            report.iec_fs_codes_seen.add(fs_code)
                            report.iec_orig_fs_codes_seen.add(orig_fs)
                            report.iec_word_lengths_seen.add(wl_code)
                            if expected_audio_rate_hz is not None:
                                if IEC_FS_CODE_TO_HZ.get(fs_code) != expected_audio_rate_hz:
                                    fail(f"IEC Fs code 0x{fs_code:x} != {expected_audio_rate_hz}")
                                if IEC_ORIG_FS_CODE_TO_HZ.get(orig_fs) != expected_audio_rate_hz:
                                    fail(f"IEC Orig Fs code 0x{orig_fs:x} != {expected_audio_rate_hz}")
                            report.iec_blocks_verified += 1
                            iec_active = False

    def decode_video_symbol(c0_w: int, c1_w: int, c2_w: int) -> None:
        nonlocal cur_frame_pixels
        decoded_lanes = []
        for idx, cw in enumerate((c0_w, c1_w, c2_w)):
            bval, disp[idx], dok = tmds_decode_video_word(cw, disp[idx])
            decoded_lanes.append(bval)
            if not dok:
                fail(f"Video running disparity mismatch on lane {idx}")
        # Store wire pixel in (lane2, lane1, lane0) = (R/Cr, G/Y, B/Cb) order.
        px = (decoded_lanes[2], decoded_lanes[1], decoded_lanes[0])
        if len(report.distinct_pixels) < 4096:
            report.distinct_pixels.add(px)
        if len(report.sample_pixels) < 64:
            report.sample_pixels.append(px)
        report.video_pixels += 1
        cur_frame_pixels += 1

    for c0, c1, c2 in symbols:
        report.total_symbols += 1
        ctrl0 = CONTROL_WORDS.get(c0)
        ctrl1 = CONTROL_WORDS.get(c1)
        ctrl2 = CONTROL_WORDS.get(c2)
        all_ctrl = (ctrl0 is not None) and (ctrl1 is not None) and (ctrl2 is not None)
        plain_ctrl = all_ctrl and (ctrl1 == (0, 0)) and (ctrl2 == (0, 0))

        # Track Extended Control Period (>=32 consecutive plain control words) after initial sync.
        if state != "INIT":
            if plain_ctrl:
                plain_ecp_run += 1
                if plain_ecp_run == 32:
                    report.ecp_count += 1
                    gap = report.total_symbols - last_ecp_tick
                    if last_ecp_tick != 0 and gap > report.max_ecp_gap_cycles:
                        report.max_ecp_gap_cycles = gap
                    last_ecp_tick = report.total_symbols
            else:
                plain_ecp_run = 0

        if state == "INIT":
            if plain_ctrl:
                state = "CONTROL"
                total_ctrl_run = 1
                plain_ctrl_run = 1
                report.control_symbols += 1
            continue

        if state == "CONTROL":
            if plain_ctrl:
                total_ctrl_run += 1
                plain_ctrl_run += 1
                report.control_symbols += 1
                if prev_vs == 0 and ctrl0[1] == 1:
                    if cur_frame_pixels:
                        report.frame_active_pixels.append(cur_frame_pixels)
                    cur_frame_pixels = 0
                prev_vs = ctrl0[1]
            elif all_ctrl and ctrl1 == (0, 1) and ctrl2 in ((0, 0), (0, 1)):
                pre_kind = "DI" if ctrl2 == (0, 1) else "VIDEO"
                pre_count = 1
                total_ctrl_run += 1
                state = "PREAMBLE"
                prev_vs = ctrl0[1]
            elif not (c0 == VIDEO_GUARD_CH0_CH2 and c1 == VIDEO_GUARD_CH1 and c2 == VIDEO_GUARD_CH0_CH2):
                # DVI mode allows direct Control -> Video without Video Preamble / Guard Band.
                if expected_hdmi:
                    fail("HDMI mode entered Video without Video Preamble and Guard Band")
                disp = [0, 0, 0]
                report.video_periods += 1
                decode_video_symbol(c0, c1, c2)
                state = "VIDEO"
            else:
                fail("Unexpected Guard Band without Preamble")
            continue

        if state == "PREAMBLE":
            expected_c2 = (0, 1) if pre_kind == "DI" else (0, 0)
            if not all_ctrl or ctrl1 != (0, 1) or ctrl2 != expected_c2:
                fail(f"Broken {pre_kind} preamble at count {pre_count}")
                state = "CONTROL"
                total_ctrl_run = 0
                plain_ctrl_run = 0
            else:
                pre_count += 1
                total_ctrl_run += 1
                prev_vs = ctrl0[1]
                if pre_count == 8:
                    if total_ctrl_run < 12:
                        fail(f"Control Period before {pre_kind} < 12 ({total_ctrl_run})")
                    if pre_kind == "DI" and total_ctrl_run < report.min_control_run_before_island:
                        report.min_control_run_before_island = total_ctrl_run
                    if pre_kind == "VIDEO" and total_ctrl_run < report.min_control_run_before_video:
                        report.min_control_run_before_video = total_ctrl_run
                    guard_count = 0
                    state = "LEADING_GUARD"
            continue

        if state == "LEADING_GUARD":
            if pre_kind == "VIDEO":
                if not (c0 == VIDEO_GUARD_CH0_CH2 and c1 == VIDEO_GUARD_CH1 and c2 == VIDEO_GUARD_CH0_CH2):
                    fail("Invalid Video Leading Guard Band")
                    state = "CONTROL"
                else:
                    guard_count += 1
                    if guard_count == 2:
                        disp = [0, 0, 0]
                        report.video_periods += 1
                        state = "VIDEO"
            else:
                t0 = TERC4_WORDS.get(c0)
                if t0 is None or (t0 & 0b1100) != 0b1100 or c1 != DATA_GUARD_CH1_CH2 or c2 != DATA_GUARD_CH1_CH2:
                    fail("Invalid Data Island Leading Guard Band")
                    state = "CONTROL"
                else:
                    prev_vs = (t0 >> 1) & 1
                    guard_count += 1
                    if guard_count == 2:
                        pkt_bit = 0
                        island_pkts = 0
                        hdr_bits = 0
                        sub_bits = [0, 0, 0, 0]
                        state = "DI_PAYLOAD"
            continue

        if state == "VIDEO":
            if plain_ctrl:
                report.control_symbols += 1
                total_ctrl_run = 1
                plain_ctrl_run = 1
                prev_vs = ctrl0[1]
                state = "CONTROL"
            else:
                decode_video_symbol(c0, c1, c2)
            continue

        if state == "DI_PAYLOAD":
            t0 = TERC4_WORDS.get(c0)
            if pkt_bit == 0 and t0 is not None and (t0 & 0b1100) == 0b1100 and c1 == DATA_GUARD_CH1_CH2 and c2 == DATA_GUARD_CH1_CH2:
                if island_pkts == 0:
                    fail("Empty Data Island (0 packets)")
                guard_count = 1
                state = "TRAILING_GUARD"
                continue
            t1 = TERC4_WORDS.get(c1)
            t2 = TERC4_WORDS.get(c2)
            if t0 is None or t1 is None or t2 is None:
                fail("Non-TERC4 symbol inside Data Island")
                state = "CONTROL"
                continue
            if island_pkts >= 18:
                fail("Data Island exceeded 18-packet HDMI limit")
            d3 = (t0 >> 3) & 1
            expected_d3 = 0 if (island_pkts == 0 and pkt_bit == 0) else 1
            if d3 != expected_d3:
                fail(f"Data Island D3 bit wrong at pkt={island_pkts} bit={pkt_bit}")
            prev_vs = (t0 >> 1) & 1
            hdr_bits |= ((t0 >> 2) & 1) << pkt_bit
            for sp in range(4):
                sub_bits[sp] |= ((t1 >> sp) & 1) << (2 * pkt_bit)
                sub_bits[sp] |= ((t2 >> sp) & 1) << (2 * pkt_bit + 1)
            if pkt_bit == 31:
                handle_packet()
                island_pkts += 1
                pkt_bit = 0
                hdr_bits = 0
                sub_bits = [0, 0, 0, 0]
            else:
                pkt_bit += 1
            continue

        if state == "TRAILING_GUARD":
            t0 = TERC4_WORDS.get(c0)
            if t0 is None or (t0 & 0b1100) != 0b1100 or c1 != DATA_GUARD_CH1_CH2 or c2 != DATA_GUARD_CH1_CH2:
                fail("Invalid Data Island Trailing Guard Band")
            report.data_islands += 1
            total_ctrl_run = 0
            plain_ctrl_run = 0
            state = "CONTROL"
            continue

    if cur_frame_pixels:
        report.frame_active_pixels.append(cur_frame_pixels)
    return report


_PAIR_TO_CONTROL: dict[tuple[int, int], int] = {v: k for k, v in CONTROL_WORDS.items()}


def itu_rgb_limited(r: int, g: int, b: int) -> tuple[int, int, int]:
    """Quantize full-range 8-bit RGB [0..255] to CTA limited range [16..235]."""
    return (
        min(235, max(16, round(16.0 + (219.0 / 255.0) * r))),
        min(235, max(16, round(16.0 + (219.0 / 255.0) * g))),
        min(235, max(16, round(16.0 + (219.0 / 255.0) * b))),
    )


def make_avi_infoframe_packet(
    *,
    y_format: int = 0,
    colorimetry: int = 0,
    quant_range: int = 0,
    vic: int = 1,
    yq_range: int = 0,
) -> tuple[int, list[int]]:
    """Build HDMI 1.4b / CEA-861-E AVI InfoFrame (HB0..2, 4 subpackets)."""
    hb = (13 << 16) | (2 << 8) | 0x82
    pb = [0] * 28
    pb[1] = ((y_format & 3) << 5) | 0x10
    pb[2] = ((colorimetry & 3) << 6) | (2 << 4) | 8
    pb[3] = (quant_range & 3) << 2
    pb[4] = vic & 0x7F
    pb[5] = (yq_range & 3) << 6
    pb[0] = (-((hb & 0xFF) + ((hb >> 8) & 0xFF) + ((hb >> 16) & 0xFF) + sum(pb[1:14]))) & 0xFF
    subs = [sum(pb[7 * s + k] << (8 * k) for k in range(7)) for s in range(4)]
    return hb, subs


def encode_control_period(count: int, *, hs: int = 0, vs: int = 0, ctl1: tuple[int, int] = (0, 0), ctl2: tuple[int, int] = (0, 0)) -> list[tuple[int, int, int]]:
    """Generate count control-period 10-bit symbol triples (CONTROL_WORDS keys are (C1=VSYNC, C0=HSYNC))."""
    c0 = _PAIR_TO_CONTROL[(vs & 1, hs & 1)]
    c1 = _PAIR_TO_CONTROL[ctl1]
    c2 = _PAIR_TO_CONTROL[ctl2]
    return [(c0, c1, c2)] * count


def encode_video_period(
    pixels_lane210: Iterable[tuple[int, int, int]],
    *,
    hs: int = 0,
    vs: int = 0,
    hdmi: bool = True,
    ctrl_len: int = 12,
) -> list[tuple[int, int, int]]:
    """Encode an active video period with HDMI Preamble + Guard Band (or direct DVI)."""
    out: list[tuple[int, int, int]] = []
    if hdmi:
        assert ctrl_len >= 12
        out.extend(encode_control_period(ctrl_len - 8, hs=hs, vs=vs))
        out.extend(encode_control_period(8, hs=hs, vs=vs, ctl1=(0, 1), ctl2=(0, 0)))
        out.extend([(VIDEO_GUARD_CH0_CH2, VIDEO_GUARD_CH1, VIDEO_GUARD_CH0_CH2)] * 2)
    disp = [0, 0, 0]
    for v2, v1, v0 in pixels_lane210:
        w0, disp[0] = tmds_encode_video_byte(v0, disp[0])
        w1, disp[1] = tmds_encode_video_byte(v1, disp[1])
        w2, disp[2] = tmds_encode_video_byte(v2, disp[2])
        out.append((w0, w1, w2))
    return out


def encode_data_island(
    packets: list[tuple[int, list[int]]],
    *,
    hs: int = 0,
    vs: int = 0,
    ctrl_len: int = 12,
) -> list[tuple[int, int, int]]:
    """Encode a complete HDMI Data Island (Control + Preamble + Guard + BCH Packets + Trailing Guard)."""
    assert ctrl_len >= 12
    out: list[tuple[int, int, int]] = []
    out.extend(encode_control_period(ctrl_len - 8, hs=hs, vs=vs))
    out.extend(encode_control_period(8, hs=hs, vs=vs, ctl1=(0, 1), ctl2=(0, 1)))
    gb0 = NIBBLE_TO_TERC4[0b1100 | ((vs & 1) << 1) | (hs & 1)]
    out.extend([(gb0, DATA_GUARD_CH1_CH2, DATA_GUARD_CH1_CH2)] * 2)
    for p_idx, (hdr24, subs56) in enumerate(packets):
        assert len(subs56) == 4
        hdr_cw = hdr24 | (bch_ecc(hdr24, 24) << 24)
        sub_cws = [s | (bch_ecc(s, 56) << 56) for s in subs56]
        for b in range(32):
            d3 = 0 if (p_idx == 0 and b == 0) else 1
            d2 = (hdr_cw >> b) & 1
            n0 = (d3 << 3) | (d2 << 2) | ((vs & 1) << 1) | (hs & 1)
            n1 = sum(((sub_cws[sp] >> (2 * b)) & 1) << sp for sp in range(4))
            n2 = sum(((sub_cws[sp] >> (2 * b + 1)) & 1) << sp for sp in range(4))
            out.append((NIBBLE_TO_TERC4[n0], NIBBLE_TO_TERC4[n1], NIBBLE_TO_TERC4[n2]))
    out.extend([(gb0, DATA_GUARD_CH1_CH2, DATA_GUARD_CH1_CH2)] * 2)
    return out


def parse_hex_symbol_file(path: str | pathlib.Path) -> list[tuple[int, int, int]]:
    """Load whitespace-separated hex TMDS triples emitted by tb_evip_wire_dump."""
    symbols: list[tuple[int, int, int]] = []
    with open(path, encoding="ascii") as handle:
        for line in handle:
            parts = line.split()
            if len(parts) == 3:
                symbols.append((int(parts[0], 16), int(parts[1], 16), int(parts[2], 16)))
    return symbols
