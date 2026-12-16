# V2.1 validation record · 2026-12-17

**English** · [简体中文](validation.zh-CN.md)

## Acceptance conditions

Zybo Z7-20, XC7Z020-1, Vivado 2025.2.1. A cable connects HDMI OUT to IN. XSDB acquires snapshots over JTAG. The board suite took **258.638 seconds** against a 300 second limit. Builds, dual-clock measurements and offline review ran separately.

| Check | Evidence | Result |
|---|---|---|
| Main loop | 9 timings, 72 directed transitions, 45 RGB audio/video cases and 9 YCbCr 4:4:4 modes | Frame, pixel, packet and PCM checks passed |
| Reference sources | 12 SD color cases, dense islands, minimum N, maximum N and jitter boundary | Four stress checks passed |
| Serial protocol | 144 combinations, plus independent Python checks of six TX captures and 707,432 RX input vectors | Model and RTL agree |
| Frequency limits | 18 digital points, 15,636,480 pixels | 30 Hz endpoints derived from 60 Hz. An adjustable source is still required |
| False acceptance | 17 dense, 49 clock stress and 193 color mutations | All 259 rejected |
| Routing | 12 implementations, minimum WNS 0.500 ns and WHS 0.200 ns | Engineering gates passed with known PHY period exceptions |

## Audio and independent clocks

- **TX scheduling**. All 13 production windows passed. VGA at 192 kHz peaked at 21.795 µs or 58.92% of the limit. Of 56 simulations, 53 passed. Three VGA controls disabled phase scheduling. Two exceeded jitter and one lacked throughput.
- **RX recovery model**. Eight cases covered five rates, two offsets and one live transition. At 192 kHz each ±1000 ppm test received 6000 pairs. Modeled occupancy ranged from 24 to 37. Direct injection exercised 120 pairs at 16, 20 and 24 bits. Physical DAC playback remains open.
- **Dual oscillators**. The PS reference is 33.3333 MHz and PL uses 125 MHz. A separate counter window measured +72.141 ppm relative offset and 48003.52 Hz equivalent audio rate. Nine modes with three-second dwell settings showed no counter errors. Relative measurements cannot establish 1 ppm absolute accuracy. Free-running sources without backpressure require long-term rate matching.

## Scope

The [matrix](evip-cts-v2.1-matrix.md) lists frame and PCM totals, timing, estimated power and 71 IDs. Thirty apply and seven are partial. Follow the [guide](evip-cts-v2.1.md) for external EDID, independent sources, display and listening checks. No certification is claimed.
