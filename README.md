# EmbeddedVideoIP

**English** · [简体中文](README.zh-CN.md)

**AXI4-Stream Video to HDMI or DVI for AMD 7 series.** A single RGB888 input supplies one pixel per clock. The IP generates video timing, color conversion, HDMI packets and serialized TMDS up to 1920 × 1080p60. Control it over AXI4-Lite with the Zynq-7000 C library.

| Selection criterion | v2.0.0 |
|---|---|
| Platform | Vivado 2025.2.1, board results on Zybo Z7-20 (XC7Z020-1). Requires a 50 MHz reference and four TMDS differential pairs |
| Placement | After the video source or scaler. Supply frame reads, scaling, HPD and DDC externally |
| Limits | Four progressive modes, 8 bpc, HDMI RGB or YCbCr 4:4:4, DVI RGB and stereo 24-bit LPCM. No 4K or Deep Color |
| Board status | All four modes displayed video. **1080p60 is experimental** with eight OSERDESE2 minimum-period violations |

[Download v2.0.0](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/tag/v2.0.0) · [Quick start](#quick-start) · [Verification](#verification) · [Documentation](#documentation)

![Single input, control, audio and TMDS output](docs/figures/video-overview.svg)

[Architecture and Draw.io sources](docs/architecture.md)

**Source and releases**　[v2.0.0](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/tag/v2.0.0) uses `ArthurPanFPGA:video:embedded_video_ip:2.0`. Versions through 1.1.2 use the previous vendor. Recreate instances and review wiring when migrating. Use Vivado directly or the optional [FPGAFlow](https://github.com/ArthurPan2026/FPGAFlow) catalog.

```sh
fpga-flow ip add EmbeddedVideoIP@2.0.0
fpga-flow ip validate
fpga-flow ip generate
```

## Features

- Input uses **R, B, G** from high byte to low. Supports backpressure, start-of-frame and end-of-line checks.
- Choose DVI-only at synthesis for full-range RGB. HDMI supports runtime RGB or YCbCr 4:4:4. Select BT.601 or BT.709 and quantization range at build time. Hardware performs conversion and writes AVI InfoFrames.
- Select 32, 44.1, 48, 96 or 192 kHz LPCM at build time. Includes asynchronous buffering, clock regeneration, mute and gain.
- The PS selects a common EDID mode, handles hot-plug, retries and DVI fallback. Commit size, mode, link and color atomically. Same-VIC updates keep clocks running.
- Inspect clocks, mode, accepted frames, dimension errors, audio FIFO faults and PHY errors.

### Clocks and bandwidth

| Mode | VIC | Pixel clock | TMDS per lane | Active throughput | RGB888 payload |
|---|---:|---:|---:|---:|---:|
| 640 × 480p60 | 1 | ≈25.179 MHz | ≈251.79 Mbit/s | ≈18.432 Mpixel/s | ≈55.296 MB/s |
| 1280 × 720p60 | 4 | 74.25 MHz | 742.5 Mbit/s | 55.296 Mpixel/s | 165.888 MB/s |
| 1920 × 1080p30 | 34 | 74.25 MHz | 742.5 Mbit/s | 62.208 Mpixel/s | 186.624 MB/s |
| 1920 × 1080p60 | 16 | 148.5 MHz | 1485 Mbit/s | 124.416 Mpixel/s | 373.248 MB/s |

VIC 1 is mandatory. `ENABLE_720P60`, `ENABLE_1080P30` and `ENABLE_1080P60` give eight masks. Each data lane carries ten bits per pixel. Active throughput uses width × height × nominal rate, excluding blanking. RGB888 uses three bytes per pixel and decimal MB.

At one pixel per `aclk`, even an unstalled 100 MHz stream falls short of 124.416 Mpixel/s at 1080p60. Budget for stalls too. **Match the active output size at the input.** For example, scale 640 × 480 to 1280 × 720 upstream for 720p60. See [VPSS](docs/vpss-integration.md).

### Resource budget

Vivado 2025.2.1, `xc7z020clg400-1`, all modes, HDMI and DVI, stereo 48 kHz. Out-of-context synthesis excludes sources, framebuffer and scaler.

| Resource | Used / available | Share | Resource | Used / available | Share |
|---|---:|---:|---|---:|---:|
| LUT | 3593 / 53,200 | 6.75% | MMCM | 3 / 4 | **75.00%** |
| Registers | 2923 / 106,400 | 2.75% | BUFGCTRL | 7 / 32 | 21.88% |
| BRAM Tile | 1 / 140 | 0.71% | BUFIO | 1 / 16 | 6.25% |
| DSP | 11 / 220 | 5.00% | BUFR | 1 / 16 | 6.25% |

Eight OSERDESE2 are also used. Only one MMCM remains. Post-synthesis WNS +0.353 ns, WHS −0.256 ns and eight Critical CDC-4 findings require [post-route review](docs/validation.md#standalone-synthesis).

## Quick start

Start with RGB color bars at 640 × 480 in DVI mode. Verify wiring, timing and color order before enabling EDID selection and audio.

1. Download the [Vivado IP](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/download/v2.0.0/EmbeddedVideoIP-2.0.0-vivado-2025.2.1.zip), [PS library](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/download/v2.0.0/EmbeddedVideoIP-PS-Zynq7000-2.0.0.zip) and [SHA256SUMS](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/download/v2.0.0/SHA256SUMS). Run `sha256sum -c SHA256SUMS`. Add `embedded-video-ip/ip_repo` in Vivado and `Video/Lib` in Vitis. Check `ArthurPanFPGA:video:embedded_video_ip:2.0` and coreRevision 5. [Reinstantiate older XCI files](docs/compatibility.md).
2. On `S_AXIS_VIDEO` map `TDATA[23:16]=R`, `[15:8]=B`, `[7:0]=G`. Mark the first pixel with TUSER[0] and each last pixel of a line with TLAST. Advance only on `TVALID && TREADY`. Connect S_AXI to the PS and assign an address. Share aclk and active-low aresetn.
3. Supply 50 MHz on hdmi_ref_clk. Constrain three data pairs and one clock pair. Connect HPD and DDC to platform GPIO and I²C. Disable optional audio initially or connect audio_pcm_clk and two 24-bit channels on S_AXIS_AUDIO_PCM at the configured rate (default 48 kHz).

With source and extracted package, generate a Zybo example with four modes and 48 kHz audio. Supply the source and board constraints separately.

```sh
vivado -mode gui -source examples/vivado/zybo_z7_20/create_gui_project.tcl \
  -tclargs "$PWD/embedded-video-ip/ip_repo"
```

Bind with `VideoOutXilinx_Bind` and check bit zero of the mode mask from `VideoOut_GetBuildCapabilities`. Prepare complete 640 × 480 frames. Call `VideoOut_ForceDviSafe`, wait for completion and call `VideoOut_Start`. Read `VideoOut_GetStatus` twice. Require config_ready=1, mode_busy=0, mode_error=0, increasing frame_count and frame_error_flags=0. Inspect the bars.

For hot-plug, use `VideoOut_UpdateConnection`, resize upstream, then call `VideoOut_ConfigureMode`. Enable audio only with a compatible sink and build. See the [C example and troubleshooting](docs/ip-package-quickstart.md).

## Verification

On Zybo Z7-20, an external integration recorded 35 separate ten-second windows (350 s). SOF measures accepted input, independent of physical display refresh.

| Mode | Passed | Input fps | Mean fps | System faults / DMA errors |
|---|---:|---:|---:|---:|
| 480p60 | 4 / 4 | 59.80 to 60.00 | 59.925 | 0 / 0 |
| 720p60 | 4 / 4 | 59.90 to 60.00 | 59.975 | 0 / 0 |
| 1080p30 | 4 / 4 | 30.00 to 30.00 | 30.000 | 0 / 0 |
| 1080p60 | 23 / 23 | 59.90 to 60.00 | 59.996 | 0 / 0 |

[CI](https://github.com/ArthurPan2026/EmbeddedVideoIP/actions/runs/48965742461) passed C host tests and 50 Python tests. Six selected XSim benches passed. XSim verified the 480p to 720p frame-height fix. Targeted formal checks covered AXI control, transitions and timing. Z3 checked 12 properties over 640 XGUI combinations and eight masks.

On 2026-12-05, the largest of nine long-window audio peaks reached 65.56% of the CTS 7-30 limit. See [protocol measurements](docs/hdmi-1.4b-conformance.md) and the [CTS matrix](docs/cts-1.4b-verification-matrix.md). Electrical compliance and ATC certification require independent evidence.

## Documentation

[Build](docs/build-and-use.md) · [Ports and modes](docs/composite-ip-api.md) · [Registers](docs/register-map.md) · [C API](software/video_out.h) · [Validation](docs/validation.md) · [Changelog](CHANGELOG.md) · [Releases](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases)

[Licenses](LICENSES/README.md) cover RTL and interfaces (CERN-OHL-W-2.0), software (Apache-2.0) and documentation (CC-BY-4.0).
