# Changelog

**English** · [简体中文](CHANGELOG.zh-CN.md)

## Unreleased

Paired English and Chinese integration, interface and validation guides and corrected the IP boundary in the diagrams. The 1.1.2 assets remain unchanged.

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
