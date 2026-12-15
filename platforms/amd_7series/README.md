# AMD 7-series platform

**English** · [简体中文](README.zh-CN.md)

Zybo Z7-20 (XC7Z020) uses 100 MHz PS FCLK1 for AXI/control and 50 MHz FCLK0 as HDMI reference. Check sustained input bandwidth for each mode.

VIC 1 uses approximately 25.178571 MHz for 480p60. VIC 4 (720p60) and 34 (1080p30) use 74.25 MHz. VIC 16 (1080p60) uses 148.5 MHz. Serialization runs at 5:1. The 742.5 MHz setting overclocks XC7Z020-1.

The composite includes an AXI video bridge, timing generator, VGA/HD references and serializer MMCM. BUFIO and BUFR drive OSERDESE2, BUFG drives pixel logic. Connect PS, DDR, VDMA, reference, resets and GPIO/IIC for HPD/DDC externally.

TMDS uses OSERDESE2 and OBUFDS. Disabling audio removes PCM FIFO and audio packet logic. Enabled builds support 24-bit LPCM, ACR and Audio InfoFrame. XSim covers protocol logic. The consuming design records final timing, display and audio capture. Porting requires PHY, clock, constraints, implementation and board validation.
