#!/usr/bin/env python3
"""Exact HDMI CTS 7-30 residual calculator for an RTL packet trace.

The RTL bench timestamps every valid sample in one Audio Sample Packet at the
same first-payload time. This program preserves that rule and uses integer
picoseconds plus rational arithmetic for the CTS average sample period.
"""

from __future__ import annotations

import argparse
import csv
import hashlib
from itertools import product
import json
import re
import sys
from dataclasses import dataclass
from decimal import Decimal
from fractions import Fraction
from pathlib import Path


PCLK_HZ = 25_178_571
H_TOTAL = 800


@dataclass(frozen=True)
class Packet:
    time_ps: int
    packet_type: int
    sample_count: int
    first_sample_index: int
    b_marker_mask: int
    phase_count: int


@dataclass(frozen=True)
class Trace:
    start_ps: int
    end_ps: int
    transmitted_samples: int
    accepted_samples: int
    packets: tuple[Packet, ...]


def ns_to_ps(value: str) -> int:
    ps = Decimal(value) * Decimal(1000)
    if ps != ps.to_integral_value():
        raise ValueError(f"trace timestamp is not an integer picosecond: {value}")
    return int(ps)


def read_trace(path: Path) -> Trace:
    packets: list[Packet] = []
    meta: tuple[int, int, int, int] | None = None
    with path.open("r", newline="", encoding="ascii") as stream:
        for row in csv.reader(stream):
            if not row:
                continue
            if row[0] == "time_ns":
                continue
            if row[0] == "META":
                if len(row) != 5:
                    raise ValueError(f"malformed META row: {row}")
                meta = (ns_to_ps(row[1]), ns_to_ps(row[2]), int(row[3]), int(row[4]))
                continue
            if len(row) != 6:
                raise ValueError(f"malformed packet row: {row}")
            packets.append(
                Packet(
                    time_ps=ns_to_ps(row[0]),
                    packet_type=int(row[1], 16),
                    sample_count=int(row[2]),
                    first_sample_index=int(row[3]),
                    b_marker_mask=int(row[4], 16),
                    phase_count=int(row[5]),
                )
            )
    if meta is None:
        raise ValueError("trace has no META record")
    start_ps, end_ps, transmitted, accepted = meta
    if end_ps <= start_ps:
        raise ValueError("trace measurement duration must be positive")
    return Trace(start_ps, end_ps, transmitted, accepted, tuple(packets))


def analyze(trace: Trace, pclk_hz: int = PCLK_HZ, h_total: int = H_TOTAL) -> dict[str, object]:
    audio_packets = [p for p in trace.packets if p.packet_type == 0x02]
    samples: list[int] = []
    marker_errors = 0
    expected_index: int | None = None
    for packet in audio_packets:
        if not 1 <= packet.sample_count <= 4:
            raise ValueError(f"invalid sample count in trace: {packet}")
        if expected_index is None:
            expected_index = packet.first_sample_index
        if packet.first_sample_index != expected_index:
            raise ValueError(
                f"sample-index discontinuity: packet has {packet.first_sample_index}, expected {expected_index}"
            )
        for slot in range(packet.sample_count):
            # Trace field is the full HB2 byte: sample_flat is bits 0..3;
            # IEC 60958 block-start B markers are bits 4..7.
            actual_b = (packet.b_marker_mask >> (4 + slot)) & 1
            expected_b = int(((expected_index + slot) % 192) == 0)
            marker_errors += actual_b != expected_b
            samples.append(packet.time_ps)
        expected_index += packet.sample_count

    n = len(samples)
    duration_ps = trace.end_ps - trace.start_ps
    if n == 0:
        raise ValueError("trace contains no audio samples")
    if n != trace.transmitted_samples:
        raise ValueError(
            f"trace has {n} samples but RTL META reports {trace.transmitted_samples}"
        )

    first_time_ps = samples[0]
    residual_numerators = [
        (timestamp_ps - first_time_ps) * n - index * duration_ps
        for index, timestamp_ps in enumerate(samples)
    ]
    r_min = min(residual_numerators)
    r_max = max(residual_numerators)
    peak_us = Fraction(r_max - r_min, 2 * n * 1_000_000)
    fs_actual = Fraction(n * 1_000_000_000_000, duration_ps)
    limit_us = Fraction(h_total * 1_000_000, pclk_hz) + Fraction(
        duration_ps, n * 1_000_000
    )

    return {
        "measurement_duration_ps": duration_ps,
        "samples": n,
        "accepted_samples": trace.accepted_samples,
        "audio_packets": len(audio_packets),
        "packet_histogram": {
            str(count): sum(p.sample_count == count for p in audio_packets)
            for count in range(1, 5)
        },
        "Fs_actual_hz": float(fs_actual),
        "residual_min_us": float(Fraction(r_min, n * 1_000_000)),
        "residual_max_us": float(Fraction(r_max, n * 1_000_000)),
        "peak_deviation_us": float(peak_us),
        "limit_us": float(limit_us),
        "cts_pass": peak_us <= limit_us,
        "two_thirds_margin_us": float((2 * limit_us - 3 * peak_us) / 3),
        "two_thirds_pass": 3 * peak_us < 2 * limit_us,
        "sample_index_errors": 0,
        "frame_marker_errors": marker_errors,
        "non_audio_packet_histogram": {
            f"0x{packet_type:02x}": sum(p.packet_type == packet_type for p in trace.packets)
            for packet_type in sorted({p.packet_type for p in trace.packets if p.packet_type != 0x02})
        },
    }


def compare_bench_log(result: dict[str, object], path: Path) -> dict[str, float]:
    text = path.read_text(encoding="utf-8", errors="replace")
    match = re.search(r"CTS730_RESULT .*?Fs_actual_Hz=([0-9.]+).*?peak_deviation_us=([0-9.]+).*?limit_us=([0-9.]+)", text)
    if not match:
        raise ValueError(f"no CTS730_RESULT row in {path}")
    rtl_fs, rtl_peak, rtl_limit = map(float, match.groups())
    comparison = {
        "rtl_Fs_actual_hz": rtl_fs,
        "model_Fs_actual_hz": float(result["Fs_actual_hz"]),
        "rtl_peak_deviation_us": rtl_peak,
        "model_peak_deviation_us": float(result["peak_deviation_us"]),
        "rtl_limit_us": rtl_limit,
        "model_limit_us": float(result["limit_us"]),
    }
    if abs(rtl_fs - comparison["model_Fs_actual_hz"]) > 0.001:
        raise AssertionError(f"model Fs does not match RTL: {comparison}")
    if abs(rtl_peak - comparison["model_peak_deviation_us"]) > 0.000002:
        raise AssertionError(f"model peak does not match RTL: {comparison}")
    if abs(rtl_limit - comparison["model_limit_us"]) > 0.000002:
        raise AssertionError(f"model limit does not match RTL: {comparison}")
    return comparison


def check_input_queue(
    trace: Trace,
    q_values: list[int],
    bench_log: Path,
    pclk_hz: int = PCLK_HZ,
    audio_rate_hz: int = 192_000,
    fifo_plus_packet_buffer_samples: int = 20,
) -> dict[str, object]:
    """Conservatively check source availability/capacity for a proposed q schedule.

    Arrival counts follow the RTL bench's integer phase accumulator. The initial
    backlog is recovered from its accepted_total and the first traced transmitted
    sample index. A 30 pixel-cycle guard before each payload covers the scheduler's
    packet preparation lead plus the sample read/gain pipeline.
    """
    text = bench_log.read_text(encoding="utf-8", errors="replace")
    match = re.search(
        r"accepted_total=(\d+).*?accepted_in_Ts=(\d+).*?transmitted_in_Ts=(\d+)", text
    )
    if not match:
        raise ValueError(f"cannot recover source counters from {bench_log}")
    accepted_total, accepted_in_window, rtl_transmitted = map(int, match.groups())
    audio = [p for p in trace.packets if p.packet_type == 0x02]
    if len(audio) != len(q_values):
        raise ValueError("q schedule length differs from traced audio opportunities")
    first_transmitted_index = audio[0].first_sample_index
    accepted_before_window = accepted_total - accepted_in_window
    initial_backlog = accepted_before_window - first_transmitted_index
    if initial_backlog < 0:
        raise ValueError("negative inferred source backlog at measurement start")

    all_trials = []
    worst_minimum_availability: int | None = None
    worst_maximum_queue = 0
    for warm_cycles in (9_999, 10_000):
        phase_at_start = (warm_cycles * audio_rate_hz) % pclk_hz
        for elapsed_offset in (-1, 0, 1):
            for margin_cycles in (22, 26, 30):
                sent = 0
                maximum_queue = 0
                minimum_before_send = 1 << 60
                first_underflow = None
                for packet, q in zip(audio, q_values):
                    delta_ps = packet.time_ps - trace.start_ps
                    elapsed_cycles = (delta_ps * pclk_hz) // 1_000_000_000_000
                    elapsed_cycles = max(0, elapsed_cycles + elapsed_offset - margin_cycles)
                    arrivals = (phase_at_start + elapsed_cycles * audio_rate_hz) // pclk_hz
                    available = initial_backlog + arrivals - sent
                    minimum_before_send = min(minimum_before_send, available)
                    maximum_queue = max(maximum_queue, available)
                    if q > available and first_underflow is None:
                        first_underflow = (packet.first_sample_index, q, available)
                    sent += q
                end_cycles = (trace.end_ps - trace.start_ps) * pclk_hz // 1_000_000_000_000
                end_arrivals = (phase_at_start + end_cycles * audio_rate_hz) // pclk_hz
                end_queue = initial_backlog + end_arrivals - sent
                trial = {
                    "warmup_cycles": warm_cycles,
                    "elapsed_offset_cycles": elapsed_offset,
                    "preparation_and_pipeline_guard_cycles": margin_cycles,
                    "initial_backlog_samples": initial_backlog,
                    "transmitted_in_window": sent,
                    "accepted_in_window": accepted_in_window,
                    "minimum_available_before_packet": minimum_before_send,
                    "maximum_queue_samples": maximum_queue,
                    "end_queue_samples": end_queue,
                    "first_underflow": first_underflow,
                    "fits_fifo_plus_packet_buffer": maximum_queue <= fifo_plus_packet_buffer_samples,
                    "matches_rtl_transmitted_count": sent == rtl_transmitted,
                }
                all_trials.append(trial)
                worst_maximum_queue = max(worst_maximum_queue, maximum_queue)
                worst_minimum_availability = (
                    minimum_before_send if worst_minimum_availability is None
                    else min(worst_minimum_availability, minimum_before_send)
                )
    return {
        "initial_backlog_samples": initial_backlog,
        "accepted_in_window": accepted_in_window,
        "rtl_transmitted_in_window": rtl_transmitted,
        "fifo_plus_packet_buffer_capacity": fifo_plus_packet_buffer_samples,
        "worst_maximum_queue_samples": worst_maximum_queue,
        "worst_minimum_available_before_packet": worst_minimum_availability,
        "all_trials_no_underflow": all(t["first_underflow"] is None for t in all_trials),
        "all_trials_fit_capacity": all(t["fits_fifo_plus_packet_buffer"] for t in all_trials),
        "all_trials_match_transmitted_count": all(t["matches_rtl_transmitted_count"] for t in all_trials),
        "trials": all_trials,
    }


def assign_packet_sizes_within_band(
    trace: Trace, band_us: str, target_samples: int | None = None
) -> dict[str, object]:
    """Find an exact 1..4 sample assignment fitting a symmetric CTS residual band.

    Packet start times and non-audio-slot occupancy are taken from the closed-loop
    RTL trace. This DP tests q>=1 at every existing audio opportunity; it therefore
    does not gain throughput by silently dropping an available sample packet.
    """
    audio = [p for p in trace.packets if p.packet_type == 0x02]
    if not audio:
        raise ValueError("trace contains no audio packet opportunities")
    target = trace.transmitted_samples if target_samples is None else target_samples
    duration_ps = trace.end_ps - trace.start_ps
    ts_ps = Fraction(duration_ps, target)
    band_ps = Fraction(Decimal(band_us) * Decimal(1_000_000))
    t0 = audio[0].time_ps

    reachable = {0}
    parent_layers: list[dict[int, tuple[int, int]]] = []
    for event_index, packet in enumerate(audio):
        time_delta = Fraction(packet.time_ps - t0)
        remaining = len(audio) - event_index - 1
        next_parent: dict[int, tuple[int, int]] = {}
        for sent in reachable:
            residual = time_delta - sent * ts_ps
            if residual < -band_ps or residual > band_ps:
                continue
            q_min = max(1, target - sent - 4 * remaining)
            q_max = min(4, target - sent - remaining)
            # Keep every sample timestamp in this packet inside [-band,+band].
            q_max = min(q_max, int((residual + band_ps) // ts_ps) + 1)
            for q in range(q_min, q_max + 1):
                next_parent.setdefault(sent + q, (sent, q))
        if not next_parent:
            return {
                "feasible": False,
                "band_us": band_us,
                "failed_at_packet": event_index,
                "audio_packet_opportunities": len(audio),
                "target_samples": target,
            }
        parent_layers.append(next_parent)
        reachable = set(next_parent)

    if target not in reachable:
        return {
            "feasible": False,
            "band_us": band_us,
            "failed_at_packet": len(audio),
            "audio_packet_opportunities": len(audio),
            "target_samples": target,
        }

    q_values = [0] * len(audio)
    sent = target
    for event_index in range(len(audio) - 1, -1, -1):
        previous, q = parent_layers[event_index][sent]
        q_values[event_index] = q
        sent = previous
    if sent != 0:
        raise AssertionError("DP predecessor chain did not return to zero samples")

    residuals: list[Fraction] = []
    sample_index = 0
    for packet, q in zip(audio, q_values):
        start_residual = Fraction(packet.time_ps - t0) - sample_index * ts_ps
        residuals.extend(start_residual - slot * ts_ps for slot in range(q))
        sample_index += q
    if sample_index != target:
        raise AssertionError("DP assignment sample total changed during reconstruction")
    r_min, r_max = min(residuals), max(residuals)
    peak_us = (r_max - r_min) / 2 / 1_000_000
    histogram = {str(q): q_values.count(q) for q in range(1, 5)}
    return {
        "feasible": True,
        "band_us": band_us,
        "target_samples": target,
        "audio_packet_opportunities": len(audio),
        "packet_histogram": histogram,
        "actual_sample_rate_hz": float(Fraction(target * 1_000_000_000_000, duration_ps)),
        "residual_min_us": float(r_min / 1_000_000),
        "residual_max_us": float(r_max / 1_000_000),
        "peak_deviation_us": float(peak_us),
        "q_schedule_sha256": hashlib.sha256(bytes(q_values)).hexdigest(),
        "q_schedule_prefix": q_values[:32],
        "q_schedule_suffix": q_values[-32:],
        "_q_values": q_values,
    }


def self_test() -> None:
    # One sample per exact interval has zero CTS residual.
    period = 1_000_000_000_000 // 48_000
    exact = Trace(0, 4 * period, 4, 4, tuple(
        Packet(i * period, 0x02, 1, i, (0x10 if i % 192 == 0 else 0), 0) for i in range(4)
    ))
    result = analyze(exact, pclk_hz=25_000_000, h_total=800)
    assert result["peak_deviation_us"] == 0.0

    # Two samples per packet at twice the sample period produce [-Ts,0] residuals.
    pair = Trace(0, 4 * period, 4, 4, (
        Packet(0, 0x02, 2, 0, 0x10, 0),
        Packet(2 * period, 0x02, 2, 2, 0x00, 0),
    ))
    result = analyze(pair, pclk_hz=25_000_000, h_total=800)
    expected_peak = float(Fraction(period, 2_000_000))
    assert abs(float(result["peak_deviation_us"]) - expected_peak) < 1e-12

    # Exhaustively compare the band-DP against every 1..4 packet-size sequence
    # for a tiny four-opportunity case.
    toy_times = (0, 1_000, 3_000, 5_000)
    toy = Trace(0, 6_000, 6, 6, tuple(
        Packet(t, 0x02, 1, i, int(i % 192 == 0), i) for i, t in enumerate(toy_times)
    ))
    band_ps = 1_000
    brute_feasible = False
    for groups in product(range(1, 5), repeat=len(toy_times)):
        if sum(groups) != 6:
            continue
        sent = 0
        residuals = []
        for t, q in zip(toy_times, groups):
            start_residual = Fraction(t) - sent * Fraction(1_000)
            residuals.extend(start_residual - k * 1_000 for k in range(q))
            sent += q
        if min(residuals) >= -band_ps and max(residuals) <= band_ps:
            brute_feasible = True
            break
    dp_result = assign_packet_sizes_within_band(toy, "1", target_samples=6)
    assert bool(dp_result["feasible"]) == brute_feasible
    assert dp_result["feasible"]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--trace", type=Path)
    parser.add_argument("--bench-log", type=Path)
    parser.add_argument("--search-bands-us", help="comma-separated exact DP bands, e.g. 10,12,14,16,18")
    parser.add_argument("--target-samples", type=int)
    parser.add_argument("--assignment-output", type=Path,
                        help="write the first feasible exact q assignment as CSV")
    parser.add_argument("--queue-check", action="store_true",
                        help="check a feasible DP assignment against RTL source counters")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        self_test()
        print("CTS730_MODEL_SELF_TEST_PASS")
    if args.trace:
        trace = read_trace(args.trace)
        analysis = analyze(trace)
        if args.bench_log:
            analysis["rtl_comparison"] = compare_bench_log(analysis, args.bench_log)
            analysis["closed_loop_pass"] = True
        if args.search_bands_us:
            searches = []
            for band in args.search_bands_us.split(","):
                if not band.strip():
                    continue
                search_result = assign_packet_sizes_within_band(trace, band.strip(), args.target_samples)
                q_values = search_result.pop("_q_values", None)
                if search_result["feasible"] and args.assignment_output:
                    audio = [p for p in trace.packets if p.packet_type == 0x02]
                    with args.assignment_output.open("w", newline="", encoding="ascii") as stream:
                        writer = csv.writer(stream)
                        writer.writerow(["event_index", "time_ps", "q", "rtl_first_sample"])
                        for event_index, (packet, q) in enumerate(zip(audio, q_values)):
                            writer.writerow([event_index, packet.time_ps, q, packet.first_sample_index])
                if search_result["feasible"] and args.queue_check:
                    if not args.bench_log:
                        raise ValueError("--queue-check requires --bench-log")
                    search_result["queue_feasibility"] = check_input_queue(
                        trace, q_values, args.bench_log
                    )
                searches.append(search_result)
                if search_result["feasible"]:
                    break
            analysis["exact_packet_size_search"] = searches
        print(json.dumps(analysis, indent=2, sort_keys=True))
    if not args.self_test and not args.trace:
        parser.error("provide --self-test or --trace")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (AssertionError, OSError, ValueError) as exc:
        print(f"CTS730_MODEL_FAIL: {exc}", file=sys.stderr)
        raise SystemExit(1)
