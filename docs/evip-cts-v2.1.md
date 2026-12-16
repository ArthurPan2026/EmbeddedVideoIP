# EmbeddedVideoIP V2.1 HDMI 1.4b digital verification guide

**English** · [简体中文](evip-cts-v2.1.zh-CN.md)

## Reading the evidence

See report/matrix.en.md for results by ID, report/audit.json for trace comparisons and SHA256SUMS for file identity. The two page numbers refer to the PDF and printed pages. The scope covers source and sink roles in Chapters 7 and 8. The project has no repeater role. SIM_ONLY denotes the listed RTL checks. BOARD_ONLY denotes the observed board conditions. MODEL_EQUIVALENT covers a modeled subset. PARTIAL identifies incomplete procedures. Exclusions depend on the declared configuration and EDID. The matrix summarizes vectors and gaps. Refer to the original specifications for complete procedures.

## Fixture and acquisition

Connect Zybo Z7-20 HDMI OUT to HDMI IN. Reserve JTAG for XSDB. The test loads volatile FPGA configurations and leaves the main loopback running. USER1 counters track lock, geometry, video, PCM, packets, corrections and dropped frames. The main RGB loop uses 48 kHz audio with 24 seconds for 1080p60, 12 for 720p50 and 8 for each other mode. All 72 directed transitions are exercised. Four additional rates and YCbCr 4:4:4 use half-second minimum frame counts. SD reference patterns cover four VICs in three encodings. DVI checks include clock loss, HPD and EDID reread.

The VGA reference sends 730 islands and 2920 packets per frame with 12 or 13 control characters. The 480p stress source sends stereo 48 kHz, 1 kHz, −20 dBFS at min N, max N and the jitter boundary. XSim checks packet types, IEC markers, sine samples and timing. These sources bypass the production scheduler but share some encoders. Both ends share one board. The digital 8-20 monitor and raster checks run separately with modeled FIFO behavior and derived half-rate limits for 30 Hz. Analog PHY electrical compliance and external 1 ppm laboratory sources remain out of scope; independent on-board oscillator offset was measured separately in the PS+PL dual-crystal hardware run below.

## Reproduction

Use Vivado and Vitis 2025.2.1, Python 3.15, GCC, Icarus and Verilator 5.054. Use report/archive-paths.json to restore the matching reports, images and simulation outputs. From the project root run the following with any path overrides saved in invocation.json.

```sh
python3.15 tools/evip_accept.py
```

The 300 s board deadline includes supplemental checks. Full builds, long simulations, log mutation and the final audit are separate. Each vivado.log records the original build command. Use a separate build folder and project-local TMPDIR for each image. Review routing, CDC, skew, setup >=0.500 ns, hold >=0.200 ns and the exact PHY minimum-period exceptions. Those exceptions require separate device qualification.

Run the non-CTS730 XSim selection from the project manifest with tools/run_video_tests.py. Run tools/evip_long.py for nine phase vectors and pass explicit names for control comparisons. Run tools/evip_sd_acr.py for four VIC 2 traces. Run `tools/evip_frequency.py` with the output directory defined by `out` in `tools/evip_raster.py`, then run tools/evip_raster.py for 18 digital points. Use python3.15 for these scripts. For offline review use tools/evip_cts_report.py build/V2.1-audit --board followed by the suite path. Package with tools/evip_evidence.py.

## V2.1 deep pre-freeze verification (independent model, ACR, EDID, dual-crystal)

- **RX decoder hardening and independent HDMI 1.4b wire audit** (`ip/video_pipeline_1_0/hdl/evip_rx_decode.sv`, `tools/hdmi14b_independent_model.py`, `tools/audit_wire_and_rx.py`, `tools/tb_evip_wire_dump.sv`, `tools/tb_evip_rx_from_model.sv`): strictly separates video vs Data Island preambles, rejects illegal Layout 0 `sample_present` masks, preserves last valid ACR values when `CTS=0`/`N=0`, enforces mutual exclusion on `Set/Clear_AVMUTE`, and suppresses false BCH parity flags when `sample_flat=1`. The independent Python reference model audited 6 differential TX wire dumps (VGA 48 kHz RGB, 480p 192 kHz limited YCbCr, 720p 44.1 kHz limited RGB, 1080p 96 kHz full/limited YCbCr, and VGA DVI) with zero protocol errors, and injected 707,432 vectors into RX with `xpm_fifo_async` enabled across 6 color/quantization modes plus correctable (`corrected=2`), uncorrectable (`errors=3`), preamble, Layout 0, AVMUTE, and `sample_flat` corner vectors.
- **Audio ACR clock recovery and sample depth boundaries** (`tools/tb_evip_rx_acr_recovery.sv`): closed-loop simulation from TX serial wires through `evip_rx_decode` into a digital ACR NCO (`128*fS = f_TMDS*N/CTS`) and 512-entry elastic buffer passed 8 scenarios (`32/44.1/48/96/192 kHz`, `±1000 ppm` frequency offsets at `192 kHz`, live `VGA->720p->480p` VIC switch) plus direct `min/max N` (`4096/20480`), tracked `CTS=26973`, and 16/20/24-bit LPCM (`C[35:32]=0x2/0xA/0xB`, 120 samples, 0 errors). Architectural boundary documented: `hdmi_pcm_packet_source` (`USE_PACKET_PHASE_CREDIT=1`) paces packets near nominal rate while its 16-entry async FIFO absorbs short-term offset (`+1000 ppm` absorbed cleanly up to `15/16` fill over 12k samples without overflow) alongside static nominal `CTS`; sustained non-coherent frequency drift beyond FIFO capacity requires dynamic `CTS` measurement.
- **Extreme EDID / E-DDC checks** (`tools/tb_evip_rx.sv`, `tools/check_rx_edid.py`, `tests/host/test_video_edid.c`): verified `VCDB QY/QS` bits, 256-block Block Map parsing, deferred HPD bank switching, 256-byte DDC readback (`PASS 64 BCH bits, ...`), and strict C99 `-Werror` host suites.
- **On-board Zybo Z7-20 PS+PL dual-crystal hardware run** (`tools/evip_dual.sv`, `tools/evip_dual.tcl`): drove TX audio PCM and RX `ps_read_pll` (`173.333333 MHz`) from PS7 `FCLKCLK[0]` (33.3333 MHz crystal, SLCR `IO_PLL=0x0001A008`, `FPGA0=0x00101800` at `325/9 MHz`) asynchronously against the 125 MHz PL `K17` crystal. After synchronizing `stream_ready` and `frames_gray`, Vivado met `WNS = 0.891 ns`, `WHS = 0.351 ns`, `CDC-1 = 0`, `CDC-4 = 0`, `CDC-10 = 0`, zero route errors, and exact 21 known PHY exceptions. Enabling `SLCR LVL_SHFTR_EN = 0xF` over JTAG measured `ps_vs_pl_ppm = +72.141 ppm` (`audio_fs = 48003.52 Hz` over `10.0588 s`) and passed all 9 resolutions (`1080p60` to `vga`) with zero errors.

## Changes and residual risks

The fixes preserve the SD trailing guard, widen the long blanking counter for 720p50, reject invalid VIC clock selection and retry a primary snapshot after a gain collision at 96 kHz. For 7-29 use 480p. For 7-30 use VGA 192 kHz and 480p 48 kHz. Extra 480p 192 kHz stress measured 20.317130 µs. SD_ECP checks the control-period bound. The three control VGA 192 kHz comparisons disable phase credit. The fixed variant also disables spread slots. Check production parameters before integration. The simulated TX tone has inverted channels. Do not mix it to mono for listening.

## External and manual work

1. Confirm product CDF, power states and EDID. For 7-1 use the specified load, a two/four-block EDID emulator and an I²C analyzer. Capture HPD low >100 ms, segment selection, full reads and SCL. The board ROM has two blocks and a five-byte VSDB. Four-block evidence is host-only.
2. Repeat source checks with independent encoding, timing, picture, protocol and audio analyzers. Use a 1 ppm timebase for 7-29. Save N, CTS, sample rate and packet timestamps. Use a separate source for receiver acquisition, valid packets, encoding and DVI.
3. Drive both frequency.json endpoints per VIC with a calibrated source within ±0.05%. Verify PHY ratings first, especially at 149.2425 MHz. Record actual lock, image position, aspect ratio, jitter, color and visible defects.
4. For 8-21 through 8-23 use a complete audio recovery and playback path. Measure clock and listen at minN, maxN, jitter and all advertised rates. Record clicks, distortion, silence or interruptions, instrument identity and calibration, observer, timestamp, image digest and raw evidence.
