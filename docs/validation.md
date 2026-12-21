# Validation record

**English** · [简体中文](validation.zh-CN.md)

## 2.1.1 · Release RTL checks

The TX AXI test transferred 2,073,600 pixels in 2,468,576 cycles including 394,976 stalled cycles. The 150 MHz budget at 60 Hz is 2,500,000 cycles. This test excludes system DDR arbitration.

| Routed design on XC7Z020-1 | LUT | FF | Setup / hold (ns) |
|---|---:|---:|---:|
| TX RGB | 3,496 | 3,030 | +0.735 / +0.201 |
| TX YCbCr | 3,440 | 2,985 | +0.689 / +0.201 |
| RX | 2,966 | 4,075 | +1.077 / +0.290 |

The TX hold margin clears the project threshold by 1 ps. Check timing again after integration. The 1080p60 PHY pulse slack was −0.320 ns.

On Zybo Z7-20 a dedicated HDMI loopback fixture covered eight modes through 1080p30 and all 56 directed transitions. Three initial RGB ready observations failed. After synchronizing RDY through two registers, the RGB rerun passed 98 windows including 30 reset injections and 49,917 frames. The fixture uses an independent pattern generator. This does not establish HDMI certification or end-to-end DDR throughput.

## 2.1.0 · Historical checks (2026-12-17)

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
