# EmbeddedVideoIP V2.1

**English** · [简体中文](README.zh-CN.md)

HDMI for AMD 7 series. Select one direction per instance with `DIRECTION`. Use two instances for simultaneous operation. Vivado 2025.2.1 uses `ArthurPanFPGA:video:embedded_video_ip:2.1`, coreRevision 6. Pair the hardware and Zynq-7000 driver packages at version 2.1.0.

| Direction | Video and stereo 24-bit PCM | Integration |
|---|---|---|
| TX · 0 | AXI4-Stream sink | 50 MHz reference. Provide upstream scaling and platform HPD and DDC |
| RX · 1 | AXI4-Stream source | 200 MHz reference and a stream clock. Drain continuously and adapt the incoming audio rate before playback |

The [nine VICs](contracts/video_modes.json) use progressive scan. TX supports 8 bpc RGB and YCbCr 4:4:4. Keep mask bit 0 set. Use 511 for all modes. Disable audio before selecting DVI only. Start with 640 × 480 RGB color bars.

![TX and RX data paths](docs/figures/video-overview.svg)

## Design and integration

[Hardware and drivers](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/tag/v2.1.0) · [Integration manual](docs/integration.md) · [Architecture and clocks](docs/architecture.md) · [Ports](docs/composite-ip-api.md) · [Registers](docs/register-map.md) · [FPGAFlow](docs/compatibility.md)

| XC7Z020-1 | LUT | FF | BRAM | DSP | WNS / WHS (ns) |
|---|---:|---:|---:|---:|---:|
| TX | 3568 | 3047 | 1 | 11 | 0.636 / 0.330 |
| RX | 3084 | 4067 | 2.5 | 11 | 1.101 / 0.330 |

Figures are for separate routed designs. **1080p60 is experimental** due to PHY minimum-period violations on this device. Asynchronous PCM needs backpressure or rate adaptation.

## Verification scope

The Zybo Z7-20 loopback covered 72 directed transitions and 45 RGB audio/video combinations in 258.638 seconds. Dual-clock testing ran separately. HDMI CTS certification remains open.

[Validation record](docs/validation.md) · [Test matrix](docs/evip-cts-v2.1-matrix.md) · [Reproduction guide](docs/evip-cts-v2.1.md) · [Licenses](LICENSES/README.md)
