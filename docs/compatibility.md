# Compatibility and migration

**English** · [简体中文](compatibility.zh-CN.md)

Product 2.0.0 uses `ArthurPanFPGA:video:embedded_video_ip:2.0`, coreRevision 5. Match hardware and PS archives from one release.

## From 1.0.4

Back up the project, modes, clocks and wiring. Replace the old XCI and reconnect manually. Remove writes for source selection, format, stride, frame address and scaling. Use VideoOut and implement frame management and scaling upstream. Keep historical GUI catalogs separate.

## Display policy

- DVI-only retains enabled modes and outputs RGB. Valid EDID without HDMI VSDB identifies a DVI sink.
- Disable input on low HPD. Valid EDID with no common compiled mode returns NO_COMMON_MODE.
- After three consecutive read or validation failures with high HPD, VideoOut_UpdateConnection returns DVI_FALLBACK. Set upstream to 640 × 480 before committing VIC 1 and safe DVI settings.

[Ports](composite-ip-api.md) · [Scaler integration](vpss-integration.md)
