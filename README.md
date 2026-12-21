# EmbeddedVideoIP V2.1.1

**English** · [简体中文](README.zh-CN.md)

**Connect an AXI4-Stream video pipeline to HDMI on AMD 7 series.** Send pixels and stereo PCM to a display, or capture both streams from an external source. Each instance has one fixed direction. Use two instances and separate control addresses for simultaneous operation.

[Product guide](docs/product-guide.md) · [Hardware and Zynq-7000 drivers](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/tag/v2.1.1) · [Bring-up](docs/ip-package-quickstart.md) · [Validation](docs/validation.md)

TX precomputes line slots and frame-size matches and registers raster timing. The composite TX reference uses a 150 MHz AXI clock. RX simplifies EDID bank access and training and captures calibration reset even if the reference clock stops. Keep the 100 MHz RX control clock running through reset.

| Direction | Video and stereo 24-bit PCM | Integration |
|---|---|---|
| TX · 0 | AXI4-Stream sink | 50 MHz reference. Provide upstream scaling and platform HPD and DDC |
| RX · 1 | AXI4-Stream source | 200 MHz reference and a stream clock. Drain continuously and adapt the incoming audio rate before playback |

TX supports [nine progressive modes](contracts/video_modes.json), 8 bpc RGB and YCbCr 4:4:4. RX can convert YCbCr 4:4:4 and 4:2:2 to RGB. **1080p60 is experimental on XC7Z020-1** because of PHY minimum-period violations.

![HDMI transmit and receive paths](docs/figures/guide-ports.svg)

## Design and integration

Use Vivado 2025.2.1 and the 2.1.1 hardware and driver pair. Confirm `ArthurPanFPGA:video:embedded_video_ip:2.1`, coreRevision 7. For a first TX test, send 640 × 480 RGB bars with audio off. Check for 640 transfers per line, 480 line endings per frame and a rising frame count. On RX, compare two status snapshots for stable dimensions and no additional drops.

[Integration](docs/integration.md) · [Architecture and clocks](docs/architecture.md) · [Ports](docs/composite-ip-api.md) · [Registers](docs/register-map.md) · [FPGAFlow](docs/compatibility.md) · [Build from source](docs/build-and-use.md)

## Resource use and timing

| XC7Z020-1 | LUT | FF | BRAM | DSP | WNS / WHS (ns) |
|---|---:|---:|---:|---:|---:|
| TX | 3568 | 3047 | 1 | 11 | 0.636 / 0.330 |
| RX | 3084 | 4067 | 2.5 | 11 | 1.101 / 0.330 |

These are separate routed designs. Recheck timing, clock crossings and PHY limits in the target system.

## Verification scope

The v2.1.1 Zybo Z7-20 loopback rerun covered eight modes, 56 directed transitions and 30 reset injections. The revised RGB fixture checked 49,917 frames. The board run excluded 1080p60. HDMI CTS certification remains open.

[Validation record](docs/validation.md) · [Test matrix](docs/evip-cts-v2.1-matrix.md) · [Reproduction guide](docs/evip-cts-v2.1.md) · [Licenses](LICENSES/README.md)
