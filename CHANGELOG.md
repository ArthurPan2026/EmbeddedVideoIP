# Changelog

**English** · [简体中文](CHANGELOG.zh-CN.md)

## 3.0.0

Regenerate both endpoints and update drivers together. The 3.0 audio interface separates PCM transfers from sampling events. TX supports seven stereo LPCM rates, automatic reference detection, a fractional VGA clock ratio and explicit loss handling. RX exposes reference validity and uses the 100 MHz control clock for audio. See the [audio guide](docs/audio-v3.md) and [validation record](docs/validation.md).

## 2.1.1

TX precomputes line slots and frame-size matches and registers raster timing. The composite TX reference uses a 150 MHz AXI clock. RX simplifies EDID bank access and training and captures calibration reset even if the reference clock stops. Keep the 100 MHz RX control clock running through reset.

Regenerate with coreRevision 7 and the matching driver. VLNV remains `ArthurPanFPGA:video:embedded_video_ip:2.1`. On XC7Z020-1, 1080p60 remains experimental due to the PHY minimum period.

[Validation record](docs/validation.md)

## 2.1.0

Adds the RX direction and its Zynq-7000 driver. Select one direction per instance. TX supports nine progressive timings and corrects SD data islands, long blanking and PCM scheduling. Reinstantiate at coreRevision 6. See the [integration manual](docs/integration.md) and [validation record](docs/validation.md).

## 2.0.0

The Vivado identifier is now `ArthurPanFPGA:video:embedded_video_ip:2.0`. The TMDS interface definitions also use the new vendor. Replace old instances and check interface bindings. The input remains a single 24-bit RBG stream with scaling upstream. Added an integration manifest and Vivado XSim checks. 1080p60 remains experimental on XC7Z020-1.

## 1.1.2

Latch dimensions at AXI4-Stream SOF to avoid reporting a height error on the previous frame after a resolution change.

## 1.1.1

- Advanced the three data islands by two TPIXEL to fix CTS 7-17 control duration while preserving CTS 7-30 jitter margin.
- Fixed DVI startup color, full-range RGB and AVI colorimetry.
- Added 64 steady-state cases, transitions, lock recovery, asynchronous audio stress, protocol monitors and hashed reports. Extended formal checks and PS EDID handling. Removed obsolete selection and scaling logic.

## 1.1.0

VLNV 2.0 replaces multiple sources with one 24-bit RBG AXI input. Reconnect 1.0.4 designs. Move source selection, format, stride and scaling upstream. VIC 1 is mandatory. Added selectable modes, DVI-only, EDID intersection, atomic commit, disconnect handling and bounded fallback.

## 1.0.0

Revision 32 added audio phase accumulation, packet staging, long CTS 7-30 models and four-mode tests. Extended InfoFrame, ACR, LPCM, BCH, quantization, YCbCr and timing tests and updated the Zynq library and EDID selection.

## Earlier work

November to early December 2026 covered flow migration, mode reset, BRAM scaling and targeted release. dev.18 and dev.28 results apply to the [older interface](docs/compatibility.md).
