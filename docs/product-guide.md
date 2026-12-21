# HDMI and AXI4-Stream interfaces

**English** · [简体中文](product-guide.zh-CN.md)

## Select the signal direction

EmbeddedVideoIP V2.1 targets AMD 7 series FPGAs with Vivado 2025.2.1. Use 2.1.0 hardware and Zynq-7000 drivers. Simultaneous TX and RX require two instances, separate base addresses and rate matching.

![Transmit and receive data paths in HDMI mode](figures/guide-ports.svg)

**Instance selection and external dependencies**

| `DIRECTION` | Video and PCM | Platform responsibilities |
|---|---|---|
| TX · 0 | AXI4-Stream inputs | Resize upstream, monitor HPD and read EDID |
| RX · 1 | AXI4-Stream outputs | Drain both streams and match playback rate |

TX supports progressive RGB and YCbCr 4:4:4 at 8 bits per component. RX can convert YCbCr 4:4:4 and 4:2:2 to RGB. PHY minimum-period violations make 1080p60 experimental on XC7Z020-1.

<!-- pagebreak -->

## Install and configure

Run FPGAFlow 2.0.0 from an empty consumer project. These commands install TX. To select RX append `--set EmbeddedVideoIP.DIRECTION=1` to the first command. The first download requires network access.

```sh
fpga-flow ip add EmbeddedVideoIP@2.1.0
fpga-flow ip validate
fpga-flow ip sync --offline
fpga-flow ip generate
```

Track `fpga-flow.lock` in the application repository. Source `.fpga-flow-ip/integrate.tcl` in an empty Block Design. Add driver sources and include paths from the adjacent `drivers.json`. When upgrading, generate into a fresh directory and compare ports and register maps for the selected direction before reusing connections.

For manual installation, download both ZIPs and the checksum file from the [release](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/tag/v2.1.0). Run `sha256sum -c SHA256SUMS` and extract both after verification. Add `embedded-video-ip/ip_repo` to Vivado. Verify `ArthurPanFPGA:video:embedded_video_ip:2.1` and coreRevision 6.

**Generation parameters and constraints**

| Parameter | Values and dependencies |
|---|---|
| `SUPPORTED_VICS` | TX mode mask. Odd values from 1 to 511 retain bit 0. Use 511 for all modes |
| `ENABLE_HDMI_AUDIO` | 1 enables PCM. Use 0 for initial video tests |
| `DVI_ONLY` | Disable audio before setting 1. TX sends RGB and omits HDMI packets |
| `AUDIO_SAMPLE_RATE_HZ` | TX accepts 32000, 44100, 48000, 96000 or 192000. RX follows its input |
| `COLORIMETRY` and `YCC_RANGE` | TX matrix 0 selects BT.601, 1 selects BT.709. Range 0 selects limited, 1 selects full |
| `RX_ENABLE_YCC` | 1 enables RX color conversion. Use an RGB source with 0 |

<!-- pagebreak -->

## Clocks, reset and stream transfers

**Clock domains and integration checks**

| Domain | Source | Check |
|---|---|---|
| TX pixels | Reference clock and MMCM | Check lock at the selected pixel frequency |
| TX DDR | Five times the pixel rate | The serializer sends two bits per cycle. 1080p60 requires 742.5 MHz |
| RX input | Incoming TMDS clock | Check delay calibration and lane alignment |
| RX outputs | Independent stream clock | Video and PCM cross through separate asynchronous FIFOs |

TX uses `aclk` for video and control, `audio_pcm_clk` for PCM and a 50 MHz `hdmi_ref_clk`. On RX supply 100 MHz to `aclk` and 200 MHz to `rx_ref_clk` for delay calibration. Both outputs use `rx_axis_clk` at 200 MHz in the loopback fixture.

Keep `aresetn` low until the platform clocks stabilize. Discard partial frames on reset and resume on a frame boundary. Assign an `s_axi` base address. Constrain the TMDS pairs per schematic and review generated clocks, crossings and routed timing.

Transfer one beat on a rising edge with both `TVALID` and `TREADY` high. Hold data and flags stable while stalled. Video bytes run R, B, G from high to low. Assert `TUSER[0]` on the first pixel of a frame and `TLAST` at each line end. Send only active pixels. PCM carries signed 24-bit samples, left in the low half and right in the high half.

Budget at least 1920 × 1080 × 60 = 124,416,000 accepted pixels per second for 1080p60. A 100 MHz input at one pixel per beat falls short even without stalls. TX composite timing uses 150 MHz. Sustain at least 82.944% accepted beats and check burst stalls and FIFO levels.

<!-- pagebreak -->

## TX mode selection and first frame

**Mode IDs, mask bits and video identification codes**

| ID and bit | VIC | Active pixels | Nominal rate (Hz) | Aspect |
|---:|---:|---:|---:|---:|
| 0 | 1 | 640 × 480 | 60 | 4:3 |
| 1 | 4 | 1280 × 720 | 60 | 16:9 |
| 2 | 34 | 1920 × 1080 | 30 | 16:9 |
| 3 | 16 | 1920 × 1080 | 60 | 16:9 |
| 4 | 2 | 720 × 480 | 60000/1001 | 4:3 |
| 5 | 3 | 720 × 480 | 60000/1001 | 16:9 |
| 6 | 17 | 720 × 576 | 50 | 4:3 |
| 7 | 18 | 720 × 576 | 50 | 16:9 |
| 8 | 19 | 1280 × 720 | 50 | 16:9 |

1. Under `Video/Lib` add `Inc` and `XilinxZynq7000` to the include paths. Compile `Src/video_out.c`, `Src/video_edid.c` and `XilinxZynq7000/video_out_xilinx.c`. Bind the base address with `VideoOutXilinx_Bind` and obtain I/O with `VideoOutXilinx_GetIo`. Keep the adapter alive.
2. Prepare 640 × 480 RGB bars. Call `VideoOut_Stop` then `VideoOut_ForceDviSafe`. Check return values and bound the polling time. Use `VideoOut_GetStatus` to confirm idle, configuration ready, mode ID 0 and no errors. Call `VideoOut_Start`.
3. Start at frame origin. Check 640 transfers per line and 480 line endings per frame. Read status twice about 100 ms apart. Expect a rising frame count and zero frame and PHY errors. Check colors and borders on the display.

Retain connection state across `VideoOut_UpdateConnection` calls. Stop on low HPD. After three failed reads use safe DVI. If valid EDID and hardware share no mode, stop and report. Otherwise pause the source, resize upstream and call `VideoOut_ConfigureMode`.

<!-- pagebreak -->

## Control bus and TX registers

Both directions use 32-bit AXI4-Lite. Offsets are in bytes from the base address. Use word alignment and `WSTRB` byte enables. One read and one write can be outstanding. Write address and data may arrive separately. Wait for the write response before readback to avoid sampling an old value.

**TX registers and key fields**

| Offset | Register and access | Function |
|---|---|---|
| `0x00` | CONTROL (RW) | Bit 0 enables streaming, bits 12:9 select mode. Resets to 0 |
| `0x04` | INPUT_SIZE (RW) | Height in upper half, width in lower half. Resets to 640 × 480 |
| `0x08` | STATUS (R) | Bit 1 busy, 2 mode error, 5 valid configuration, 28:25 active mode |
| `0x0C` | FRAME_COUNT (R) | Accepted frame starts |
| `0x10` | FRAME_ERRORS (R) | Bit 0 width, 1 height, 2 data before frame start |
| `0x14` | AUDIO_GAIN_Q15 (RW) | Driver range 0 to 32768. Resets to unity at 32768 |
| `0x18` | AUDIO_STATUS (R) | Bit 0 enabled, 1 underflow, 2 overflow, 4:3 PHY errors |
| `0x1C` | SUPPORTED_VICS (R) | Bits 8:0 hold the mode mask |

Write dimensions first, then CONTROL. Bit 3 selects HDMI, 4 selects YCbCr, 5 requests audio and 6 mutes it. Clear bits 3 through 5 for DVI. Set bit 7 in the same write when changing mode or bits 4:3. Write 1 to bit 8 to clear errors. Bits 7 and 8 read as zero. Invalid combinations return `SLVERR` and preserve the previous control value.

For 1280 × 720, check that mask bit 1 is set, HDMI is available and STATUS bit 1 is clear. Stop streaming. Write `INPUT_SIZE=0x02D00500` and `CONTROL=0x00000288`. This commits mode 1, HDMI, RGB and no audio. Once STATUS shows mode 1, ready, idle and no mode error, write `CONTROL=0x00000209` to start.

<!-- pagebreak -->

## RX status and EDID replacement

Connect `tmds_rx`, `rx_ddc_scl`, `rx_ddc_sda` and `rx_hpd`. Check pull-ups and level translation. Compile `Video/Lib/Src/video_rx.c` and include `video_rx.h`. Use the correct driver because RX and TX assign different meanings to the same offsets.

**RX control and snapshot registers**

| Offset | Name | Access and function |
|---|---|---|
| `0x00` | ID | Read only. Expect `0x45560210` |
| `0x04` | CONTROL | Bit 0 resets PHY, 1 disables HPD. Write 1 to bit 2 to commit EDID |
| `0x08` | LINK | Read only. Bit 2 HPD, 3 busy, 4 rejected |
| `0x0C` / `0x10` | EVENTS / MASK | Write 1 to clear an event. A mask bit of 1 enables its interrupt |
| `0x14` / `0x40` | DDC_READS / CLOCK_KHZ | Read DDC activity and input clock frequency in kHz |
| `0x80` / `0x88` | SIZE / FRAMES | Read height in upper half and width in lower half. FRAMES counts frames |
| `0x8C` | DROPS | Read PCM overflows in upper half and dropped frames in lower half |
| `0x94` / `0x98` | N / CTS | Read the audio clock regeneration values |
| `0xA0` / `0xAC` | ERRORS / INFO | Read packet error count and stream status |

When LINK masked by `0xE3` equals `0xE3` and INFO bit 2 is set, call `evip_rx_read`. Compare two successful snapshots for stable dimensions, increasing frames and no new drops or packet errors. Event bits 0 through 3 flag changes in lock, drops, packet errors and an EDID rejection, respectively. Pending events take priority over a simultaneous clear. CONTROL, EVENTS and MASK reset to zero. Invalid RX offsets read as zero and ignore writes without a bus error.

Active EDID starts at `0x100` and shadow at `0x200`. Pass 256 bytes to `evip_rx_set_edid`. Each 128-byte block must sum to zero modulo 256. Hardware also checks the header, extension and capability bits. Allow at least 120 ms for HPD low plus bus waiting time. The timeout counts reads. Check LINK and active contents before retrying.

<!-- pagebreak -->

## Audio rate and flow control

**Audio packets in HDMI data islands**

| Packet | Purpose | Verification |
|---|---|---|
| Audio Sample | Left and right samples | Use distinct channel sequences and check each pair in order |
| ACR | Values of N and CTS | Derive the sample rate from the measured TMDS clock and check drift |
| Audio InfoFrame | Audio stream description | Check the checksum and compare the channel configuration with the samples |

TX schedules data islands during video blanking. DVI omits audio packets. RX checks header and subpacket BCH before parsing the audio payload.

For TX confirm sink support for stereo 24-bit LPCM at the selected rate. Select HDMI, enable audio and unmute. At 48 kHz expect 48000 accepted pairs per second. Count handshakes only while audio is enabled. Samples acknowledged with audio disabled are discarded. Set gain with `VideoOut_SetAudioGainQ15`.

RX uses asynchronous FIFOs of 2048 video beats and 512 PCM beats. A full video FIFO can truncate a frame. Discard that partial frame and resynchronize at the next frame start. PCM overflow loses samples. The input link cannot respond to AXI backpressure. Provide external buffering for longer stalls.

RX estimates the sample rate as the TMDS clock frequency times N divided by 128 × CTS. A zero CTS invalidates the estimate. Match the rate over time when feeding a free-running DAC. More buffering only postpones overflow or underflow.

<!-- pagebreak -->

## Troubleshooting and verification scope

**Fault isolation by symptom**

| Symptom | First checks and recovery criteria |
|---|---|
| TX count stalled | Check enable, configuration valid and first-pixel handshake. Confirm repeated frame increments |
| Counting but blank | Check reference, differential constraints and sink capability. Return to mode 0 and verify full bars |
| Wrong colors | Check R, B, G packing and quantization range. Test red, green and blue separately |
| Intermittent RX | Monitor DROPS with ready held high. Verify output throughput and no further increments |
| Silence or gaps | Check HDMI, mute and gain. Match sample rates and check again for underflow and overflow |

**Historical baseline for separate routed XC7Z020-1 designs and power estimates**

| Path | LUT | FF | BRAM | DSP | WNS / WHS (ns) | Power (W) |
|---|---:|---:|---:|---:|---:|---:|
| TX | 3568 | 3047 | 1 | 11 | 0.636 / 0.330 | 0.503 |
| RX | 3084 | 4067 | 2.5 | 11 | 1.101 / 0.330 | 0.277 |

Vivado power confidence was medium for TX and low for RX. Setup and hold margins do not cover PHY minimum-period violations. Recheck timing and power in the integrated design.

The V2.1 Zybo Z7-20 test connected HDMI output to input by cable. The 258.638-second loopback covered 72 directed transitions, 45 RGB audio/video combinations and 9 YCbCr 4:4:4 cases. Separate serial checks covered 144 combinations. All 13 long audio windows with production scheduling passed. Three VGA controls with phase scheduling disabled failed.

Run `fpga-flow ip acceptance plan` in the source root to inspect test mappings. After running project tests, use `fpga-flow ip acceptance audit` to compare evidence against current inputs. Instrument measurements, external interoperability and HDMI certification remain separate tasks.
