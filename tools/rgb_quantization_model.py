#!/usr/bin/env python3
"""Exhaustively validate the exact full-range to HDMI limited-range identity."""

from __future__ import annotations

import json


def reference_quotient(component: int) -> int:
    return (219 * component + 127) // 255


def reduced_quotient(component: int) -> tuple[int, dict[str, int]]:
    numerator = 36 * component + 127
    high = numerator >> 8
    low = numerator & 0xFF
    high_plus_low = high + low
    quotient = high + int(high_plus_low >= 255)
    return component - quotient, {
        "numerator": numerator,
        "high": high,
        "low": low,
        "high_plus_low": high_plus_low,
        "complement_quotient": quotient,
    }


def validate() -> dict[str, int | bool]:
    mismatches: list[dict[str, int]] = []
    numerators: list[int] = []
    correction_sums: list[int] = []
    outputs: list[int] = []

    for component in range(256):
        reduced, terms = reduced_quotient(component)
        expected = reference_quotient(component)
        numerators.append(terms["numerator"])
        correction_sums.append(terms["high_plus_low"])
        outputs.append(16 + reduced)
        if reduced != expected:
            mismatches.append({"component": component, "expected": expected, "actual": reduced})

    max_correction_sum = max(correction_sums)
    if mismatches:
        raise AssertionError(f"exact RGB quantization identity failed: {mismatches[:4]}")
    if max(numerators) >= 1 << 14:
        raise AssertionError("14-bit numerator does not cover the entire component range")
    if max_correction_sum >= 510:
        raise AssertionError("one quotient correction is insufficient for high+low")
    if min(outputs) != 16 or max(outputs) != 235:
        raise AssertionError(f"limited-range bounds changed: {min(outputs)}..{max(outputs)}")

    return {
        "input_values_checked": 256,
        "mismatch_count": 0,
        "numerator_min": min(numerators),
        "numerator_max": max(numerators),
        "numerator_bits": 14,
        "high_plus_low_min": min(correction_sums),
        "high_plus_low_max": max_correction_sum,
        "limited_output_min": min(outputs),
        "limited_output_max": max(outputs),
        "exact_identity": True,
    }


if __name__ == "__main__":
    print(json.dumps(validate(), indent=2, sort_keys=True))
