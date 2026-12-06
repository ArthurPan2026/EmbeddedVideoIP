# Changelog

## 1.0.0

- Reworked HDMI audio packet scheduling around explicit phase credit and packet staging, with mathematical models and long-window CTS 7-30 checks.
- Expanded HDMI 1.4b digital source checks for video framing, InfoFrames, ACR, LPCM sample packets, BCH, and packet timing.
- Added four-profile composite transmission coverage for 480p60, 720p60, 1080p30, and 1080p60, including RGB quantization and YCbCr paths.
- Updated the Zynq-7000 PS library and EDID support for display capability parsing and output mode selection.
- Raised the Vivado IP core revision to 32 and aligned the hardware IP and PS library release identities.
