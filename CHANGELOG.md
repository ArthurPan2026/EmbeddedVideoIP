# Changelog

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
