# EmbeddedVideoIP V3.0.0 integration manual

**English** · [简体中文](integration.zh-CN.md)

## 1　Choose direction and clocks

Direction is fixed per instance. Allocate separate AXI4-Lite addresses for simultaneous operation. A pass-through system must handle unequal frame rates. RX has no frame store and cannot absorb arbitrary backpressure.

| Function | TX · DIRECTION=0 | RX · DIRECTION=1 |
|---|---|---|
| Video | s_axis_video input | m_axis_video output |
| Stereo PCM | s_axis_audio_pcm input | m_axis_audio_pcm output |
| Reference | hdmi_ref_clk, 50 MHz | rx_ref_clk, 200 MHz |
| Streams | aclk for video, audio_pcm_clk for audio | rx_axis_clk for video, aclk for PCM and its reference |
| DDC and HPD | Platform manages discovery | Dual-bank EDID and HPD |

Use a 100 MHz RX control clock. Size the stream clock for peak video and stalls. The main fixture uses 200 MHz. RX and the audio monitor are both sources. Buffer and adapt the sample rate before driving an independent DAC.

## 2　Install and connect

Use these commands only if your catalog includes 3.0.0. Otherwise install the release manually. Use FPGAFlow 2.0.1 in a fresh consumer project. For RX append `--set EmbeddedVideoIP.DIRECTION=1` to the first command. See the [product guide](product-guide.md) for parameter choices and diagnostic procedures.

```sh
fpga-flow ip add EmbeddedVideoIP@3.0.0
fpga-flow ip validate
fpga-flow ip sync --offline
fpga-flow ip generate
```

Source `.fpga-flow-ip/integrate.tcl` in an empty Block Design. Add sources and include paths from `drivers.json`. Assign pins, clocks, active-low resets and addresses at platform level. See [manual installation and Vitis examples](ip-package-quickstart.md).

## 3　First frame and first audio sample

1. **TX** Start at VIC 1 with 640 × 480 RGB bars and audio off. Pack R, B, G from high to low. Send active pixels only. Assert TUSER on the first pixel and TLAST on each line end. Expect 480 line ends and 640 transfers per line.
2. Intersect SUPPORTED_VICS with sink EDID. Bit order is VIC 1, 4, 34, 16, 2, 3, 17, 18, 19. Prepare the upstream size before committing mode and link together. For DVI use RGB and disable audio first.
3. **RX** Check ID `0x45560210`. Wait for all LINK bits selected by `0xE3` and INFO bit 2. Call `evip_rx_read` twice. Check stable dimensions, advancing frames and unchanged drop and error counters.
4. Enable 48 kHz stereo PCM with a pair of 24-bit samples per beat. Check N, CTS and handshakes. Estimate the sample rate as TMDS frequency × N / (128 × CTS). A zero CTS provides no new estimate.

## 4　Diagnostics

| Symptom | Inspect | Action |
|---|---|---|
| Blank RX | LINK bits 0, 1, 7:5 and HPD bit 2 | Check lock, calibration, lane alignment and EDID |
| Wrong colors | AVI, RBG order and quantization | Check solid red, green and blue before changing the matrix |
| Interrupted picture | Low 16 bits of DROPS and BAD_FRAMES deltas | Hold TREADY high and check throughput and input timing |
| Interrupted audio | High 16 bits of DROPS and actual rate | Separate overflow from persistent drift and check backpressure or rate conversion |
| EDID update fails | LINK bit 3 busy and bit 4 rejected | Submit two checksummed blocks totaling 256 bytes via `evip_rx_set_edid` and wait for HPD recovery |

Use the correct [register map](register-map.md) for each direction. See [clocks](architecture.md) and [validation limits](validation.md).
