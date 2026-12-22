# EmbeddedVideoIP v3.0.0

**English** · [简体中文](README.zh-CN.md)

**Connect an AXI4-Stream video pipeline to HDMI on AMD 7 series.** Send pixels and stereo PCM to a display, or capture both streams from an external source. Each instance has one fixed direction. Use two instances and separate control addresses for simultaneous operation.

[v3 audio wiring, clocking and control](docs/audio-v3.md) · [Previous stable release v2.1.1](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/tag/v2.1.1)

The audio engine separates sample timing from PCM transfers. TX accepts bursts paced locally or tracks an external reference. RX exports a recovered sample enable. Negotiate the downstream audio capabilities before forwarding.

| Direction | Video and stereo 24-bit PCM | Integration |
|---|---|---|
| TX · 0 | AXI4-Stream sink | 50 MHz reference. Provide upstream scaling and platform HPD and DDC |
| RX · 1 | AXI4-Stream source | 200 MHz reference and video stream clocks, 100 MHz control and PCM clock |

TX supports [nine progressive modes](contracts/video_modes.json), 8 bpc RGB and YCbCr 4:4:4. RX can convert YCbCr 4:4:4 and 4:2:2 to RGB. **1080p60 is experimental on XC7Z020-1** because of PHY minimum-period violations.

![HDMI transmit and receive paths](docs/figures/guide-ports.svg)

## Design and integration

Use Vivado 2025.2.1 and the 3.0.0 hardware and driver pair. Confirm `ArthurPanFPGA:video:embedded_video_ip:3.0`, coreRevision 1. For a first TX test, send 640 × 480 RGB bars with audio off. Check for 640 transfers per line, 480 line endings per frame and a rising frame count. On RX, compare two status snapshots for stable dimensions and no additional drops.

[Integration](docs/integration.md) · [Architecture and clocks](docs/architecture.md) · [Ports](docs/composite-ip-api.md) · [Registers](docs/register-map.md) · [FPGAFlow](docs/compatibility.md) · [Build from source](docs/build-and-use.md)

## v3.0.0 validation

[Download hardware, drivers and guides](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/tag/v3.0.0). Regenerate both endpoints and update drivers together. RX video uses 200 MHz `rx_axis_clk`. PCM and recovered sample events use 100 MHz `aclk`.

The Zybo Z7-20 loopback checked 9,064,105 stereo pairs in 70 stable windows. A separate VGA 48 kHz check covered another 434,158 pairs with no new sample, pixel or packet errors. The fixture shares one oscillator. Serializer period violations keep 1080p60 experimental on XC7Z020-1. See the [validation record](docs/validation.md).

## Historical resource and validation baseline (v2.1.1)

| XC7Z020-1 | LUT | FF | BRAM | DSP | WNS / WHS (ns) |
|---|---:|---:|---:|---:|---:|
| TX | 3568 | 3047 | 1 | 11 | 0.636 / 0.330 |
| RX | 3084 | 4067 | 2.5 | 11 | 1.101 / 0.330 |

These are separate routed designs. Recheck timing, clock crossings and PHY limits in the target system.

### Previous stable release coverage

The v2.1.1 Zybo Z7-20 loopback rerun covered eight modes, 56 directed transitions and 30 reset injections. The revised RGB fixture checked 49,917 frames. The board run excluded 1080p60. HDMI CTS certification remains open.

[Validation record](docs/validation.md) · [Test matrix](docs/evip-cts-v2.1-matrix.md) · [Reproduction guide](docs/evip-cts-v2.1.md) · [Licenses](LICENSES/README.md)
