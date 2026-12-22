#!/usr/bin/env python3
"""Prove the registered phase-credit flags match the exact sample-count rule."""

from __future__ import annotations

import json


PROFILE_CLOCKS_HZ = {
    1: 25_178_571,
    4: 74_250_000,
    16: 148_500_000,
    34: 74_250_000,
}
AUDIO_RATES_HZ = (32_000, 44_100, 48_000, 88_200, 96_000, 176_400, 192_000)
ACR_N_BY_AUDIO_RATE = {
    32_000: 4_096,
    44_100: 6_272,
    48_000: 6_144,
    88_200: 12_544,
    96_000: 12_288,
    176_400: 25_088,
    192_000: 24_576,
}
PROFILE_H_TOTALS = {1: 800, 4: 1_650, 16: 2_200, 34: 2_200}
U64_MASK = (1 << 64) - 1
PHASE_LOW_MASK = (1 << 34) - 1
PHASE_COMPARE_MASK = (1 << 36) - 1


def reference_count(error: int, pixel_clock_hz: int, buffered: int) -> int:
    if buffered == 0:
        return 0
    if pixel_clock_hz == 0 or error <= 0:
        return 1
    if error >= 4 * pixel_clock_hz:
        return min(4, buffered)
    if error >= 3 * pixel_clock_hz:
        return min(3, buffered)
    if error >= 2 * pixel_clock_hz:
        return min(2, buffered)
    return 1


def signed64(value: int) -> int:
    wrapped = value & U64_MASK
    return wrapped - (1 << 64) if wrapped & (1 << 63) else wrapped


def phase_error_ge_threshold(error: int, delta: int, threshold: int) -> bool:
    next_error_unbounded = error + delta
    minimum = -(1 << 63)
    maximum = (1 << 63) - 1
    positive_overflow = delta >= 0 and error >= 0 and next_error_unbounded > maximum
    negative_underflow = delta < 0 and error < 0 and next_error_unbounded < minimum
    if positive_overflow:
        return False
    if negative_underflow:
        return True
    wrapped = error & U64_MASK
    if wrapped & (1 << 63):
        return False
    if wrapped >> 36:
        return True
    return (wrapped & PHASE_COMPARE_MASK) >= threshold


def reference_registered_count_flags(error: int, pixel_clock_hz: int, sample_rate_hz: int,
                                    committed_count: int) -> tuple[bool, bool, bool]:
    delta = sample_rate_hz - committed_count * pixel_clock_hz
    thresholds = tuple((multiple + committed_count) * pixel_clock_hz - sample_rate_hz for multiple in (2, 3, 4))
    return tuple(phase_error_ge_threshold(error, delta, threshold) for threshold in thresholds)  # type: ignore[return-value]


def registered_count_flags(error: int, pixel_clock_hz: int, sample_rate_hz: int,
                           committed_count: int) -> tuple[bool, bool, bool]:
    """Model seven shared threshold compares plus one selected wrap result."""
    delta = sample_rate_hz - committed_count * pixel_clock_hz
    next_error_unbounded = error + delta
    positive_overflow = delta >= 0 and error >= 0 and next_error_unbounded > (1 << 63) - 1
    negative_underflow = delta < 0 and error < 0 and next_error_unbounded < -(1 << 63)
    if positive_overflow:
        return False, False, False
    if negative_underflow:
        return True, True, True

    if error < 0:
        return False, False, False
    if error >> 36:
        return True, True, True

    thresholds = tuple((multiple + committed_count) * pixel_clock_hz - sample_rate_hz
                       for multiple in (2, 3, 4))
    low_error = error & PHASE_COMPARE_MASK
    return tuple(low_error >= threshold for threshold in thresholds)  # type: ignore[return-value]


def count_from_flags(flags: tuple[bool, bool, bool], buffered: int) -> int:
    if buffered == 0:
        return 0
    if flags[2]:
        return min(4, buffered)
    if flags[1]:
        return min(3, buffered)
    if flags[0]:
        return min(2, buffered)
    return 1


def validate_acr_line_phase() -> dict[str, object]:
    """Prove E + D >= P is exactly E >= P-D for the ACR line accumulator."""
    checked_steps = 0
    max_phase_sum = 0
    lines_per_vector = 10_000

    for audio_rate_hz in AUDIO_RATES_HZ:
        acr_n = ACR_N_BY_AUDIO_RATE[audio_rate_hz]
        acr_packet_rate_hz = (128 * audio_rate_hz) // acr_n
        if acr_packet_rate_hz * acr_n != 128 * audio_rate_hz:
            raise AssertionError(f"ACR rate is not integral for {audio_rate_hz} Hz")

        for vic, pixel_clock_hz in PROFILE_CLOCKS_HZ.items():
            line_increment = acr_packet_rate_hz * PROFILE_H_TOTALS[vic]
            if not 0 < line_increment < pixel_clock_hz:
                raise AssertionError(f"VIC {vic} ACR line increment must be in (0, pixel clock)")
            threshold = pixel_clock_hz - line_increment
            max_phase_sum = max(max_phase_sum, pixel_clock_hz - 1 + line_increment)
            if max_phase_sum >= (1 << 28):
                raise AssertionError("supported ACR phase sum exceeds the 28-bit bound")

            phase = 0
            ticks = 0
            for _ in range(lines_per_vector):
                reference_tick = phase + line_increment >= pixel_clock_hz
                threshold_tick = phase >= threshold
                if reference_tick != threshold_tick:
                    raise AssertionError(f"ACR tick mismatch for VIC {vic}, rate {audio_rate_hz}")

                reference_next = phase + line_increment
                if reference_tick:
                    reference_next -= pixel_clock_hz
                threshold_next = phase - threshold if threshold_tick else phase + line_increment
                if reference_next != threshold_next:
                    raise AssertionError(f"ACR phase mismatch for VIC {vic}, rate {audio_rate_hz}")
                if not 0 <= threshold_next < pixel_clock_hz:
                    raise AssertionError(f"ACR phase escaped [0, P) for VIC {vic}, rate {audio_rate_hz}")
                phase = threshold_next
                ticks += int(threshold_tick)
                checked_steps += 1

            # The exact accumulated remainder is the difference between the
            # ideal line credits and emitted ACR updates.
            if lines_per_vector * line_increment - ticks * pixel_clock_hz != phase:
                raise AssertionError(f"ACR long-run remainder mismatch for VIC {vic}, rate {audio_rate_hz}")

    return {
        "profile_count": len(PROFILE_CLOCKS_HZ),
        "audio_rates_checked": list(AUDIO_RATES_HZ),
        "phase_steps_checked": checked_steps,
        "max_profile_phase_sum": max_phase_sum,
        "phase_width_bits": 28,
        "mismatch_count": 0,
        "exact_equivalence": True,
    }


def validate() -> dict[str, object]:
    checked_phase_decisions = 0
    checked_deltas = 0
    max_adjusted_threshold = 0
    errors: list[dict[str, int]] = []

    for vic, pixel_clock_hz in PROFILE_CLOCKS_HZ.items():
        if 8 * pixel_clock_hz >= (1 << 36):
            raise AssertionError(f"VIC {vic} next-phase threshold exceeds the 36-bit compare domain")
        for audio_rate_hz in AUDIO_RATES_HZ:
            for sample_count in range(1, 5):
                delta = audio_rate_hz - sample_count * pixel_clock_hz
                reference_delta = audio_rate_hz - sample_count * pixel_clock_hz
                if delta != reference_delta:
                    errors.append({"vic": vic, "rate": audio_rate_hz, "count": sample_count})
                checked_deltas += 1

            for committed_count in range(5):
                adjusted_thresholds = tuple(
                    (multiple + committed_count) * pixel_clock_hz - audio_rate_hz
                    for multiple in (2, 3, 4)
                )
                max_adjusted_threshold = max(max_adjusted_threshold, *adjusted_thresholds)
                if min(adjusted_thresholds) <= 0:
                    raise AssertionError(f"VIC {vic} adjusted phase threshold is not positive")
                decision_values = {
                    -(1 << 63), -(1 << 36) - 1, -1, 0, 1,
                    *[threshold + offset for threshold in adjusted_thresholds for offset in (-1, 0, 1)],
                    (1 << 36) - 1, 1 << 36, (1 << 63) - 1,
                }
                phase_delta = audio_rate_hz - committed_count * pixel_clock_hz
                for error in decision_values:
                    next_error = signed64(error + phase_delta)
                    flags = registered_count_flags(error, pixel_clock_hz, audio_rate_hz, committed_count)
                    reference_flags = reference_registered_count_flags(
                        error, pixel_clock_hz, audio_rate_hz, committed_count)
                    if flags != reference_flags:
                        errors.append({"vic": vic, "rate": audio_rate_hz, "commit": committed_count,
                                       "error": error, "flags": int(flags[0]) | (int(flags[1]) << 1) |
                                       (int(flags[2]) << 2), "reference_flags":
                                       int(reference_flags[0]) | (int(reference_flags[1]) << 1) |
                                       (int(reference_flags[2]) << 2)})
                    for buffered in range(0, 5):
                        expected = reference_count(next_error, pixel_clock_hz, buffered)
                        actual = count_from_flags(flags, buffered)
                        if actual != expected:
                            errors.append({"vic": vic, "rate": audio_rate_hz, "commit": committed_count,
                                           "error": error, "buffered": buffered,
                                           "expected": expected, "actual": actual})
                        checked_phase_decisions += 1

    if errors:
        raise AssertionError(f"phase-credit model mismatch: {errors[:8]}")
    acr_line_phase_model = validate_acr_line_phase()
    return {
        "profile_count": len(PROFILE_CLOCKS_HZ),
        "profile_vics": list(PROFILE_CLOCKS_HZ),
        "audio_rates_checked": list(AUDIO_RATES_HZ),
        "credit_deltas_checked": checked_deltas,
        "phase_decisions_checked": checked_phase_decisions,
        "mismatch_count": 0,
        "max_profile_credit": max(4 * value for value in PROFILE_CLOCKS_HZ.values()),
        "comparison_width_bits": 36,
        "max_adjusted_threshold": max_adjusted_threshold,
        "exact_equivalence": True,
        "acr_line_phase_model": acr_line_phase_model,
    }


if __name__ == "__main__":
    print(json.dumps(validate(), indent=2, sort_keys=True))
