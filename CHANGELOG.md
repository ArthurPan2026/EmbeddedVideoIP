# Changelog

## 1.1.2

- 在 AXI4-Stream 视频帧首锁存输入尺寸，修复分辨率切换时上一帧被误判为高度错误的问题。

## 1.1.1

- Fixed HDMI 1.4b CTS 7-17 minimum control-period violation in `hdmi_line_slot_scheduler` by shifting the three-island phase start two TPIXEL earlier so all four video profiles maintain at least 12 control characters before every non-control transition while preserving CTS 7-30 audio jitter margins.
- Fixed DVI full-range RGB quantization and DVI-safe startup color selection in `embedded_video_ip_7series_tx`, ensuring DVI framing always outputs full-range RGB across VIC 1/4/34/16.
- Expanded HDMI 1.4b digital CTS Phase 2 verification with differential serial timing/pixel/InfoFrame/ECP/control-period enforcement (`tb_hdmi_source_protocol_monitor` and `hdmi_14b_cts_scoreboard`), a 64-case steady-state compliance matrix (`tb_cts_protocol_full_compliance`), dynamic mode/link/lock-recovery stress (`tb_cts_dynamic_transitions_stress`), async audio drift/underflow/backpressure stress (`tb_cts_audio_async_drift_and_underflow`), and SHA-256-verified report generation (`tools/generate_cts_verification_matrix.py` and `docs/cts-1.4b-verification-matrix.md`).
- Clarified AVI colorimetry signaling in `contracts/hdmi_source_cts.json` and `docs/hdmi-1.4b-conformance.md` per HDMI 1.4b Sections 6.7.1 and 8.2.1 (RGB uses format default C=00; YCbCr 4:4:4 explicitly signals BT.601/BT.709).
- Added formal verification harnesses under `tests/formal/`, refined PS EDID/video-out handling, and removed legacy 1.0.x scaler/source HDL, testbenches, and stale generated example files.

## 1.1.0

- Replaced the multi-source/scaler top with one 24-bit AMD AXI4-Stream Video input using TUSER[0]=SOF, TLAST=EOL, RBG component lanes and TREADY backpressure.
- Removed source selection, source format conversion, stride/frame-start and scaler geometry from the packaged EVIP core. Consumers normalize their video stream and may add AMD Video Processing Subsystem Scaler Only upstream.
- Added four compile-time output-mode capabilities, with 640x480p60/VIC 1 required and other modes optional. The maximum input size is derived from enabled outputs; the selected input size must exactly match the selected output mode.
- Added a DVI-only build option and a mode-aware PS API for EDID/build-capability intersection, atomic output mode/link/color commit, HPD disconnect handling and bounded invalid-EDID DVI-safe fallback.
- Added runtime RGB/YCbCr selection, HDMI-only packet/audio capability gating, updated register map, migration guide and XGUI/RTL/host acceptance coverage.
- Raised the Vivado VLNV to panfpga.org:video:embedded_video_ip:2.0. This is a breaking interface change; 1.0.4 XCI instances require replacement and reconnection.

## 1.0.0

- Reworked HDMI audio packet scheduling around explicit phase credit and packet staging, with mathematical models and long-window CTS 7-30 checks.
- Expanded HDMI 1.4b digital source checks for video framing, InfoFrames, ACR, LPCM sample packets, BCH, and packet timing.
- Added four-profile composite transmission coverage for 480p60, 720p60, 1080p30, and 1080p60, including RGB quantization and YCbCr paths.
- Updated the Zynq-7000 PS library and EDID support for display capability parsing and output mode selection.
- Raised the Vivado IP core revision to 32 and aligned the hardware IP and PS library release identities.
