# HDMI 1.4b CTS verification matrix

**English** · [简体中文](cts-1.4b-verification-matrix.zh-CN.md)

Historical snapshot of bench.json and run.log under `build/fpga-flow/tests/rtl`. The report checks SHA-256. Provenance applies only to the recorded worktree. The runner rechecks fingerprints before reuse. Pending and running labels refer to the snapshot.

| CTS | Scope | Bench and result |
| --- | --- | --- |
| 7-1 · DDC | system_integration | Check the host log of the selected regression |
| 7-2..7-15 · Electrical source tests | excluded_electrical_scope | — |
| 7-16 · Legal Codes | in_scope | `tb_hdmi_primitives` · MODEL_EQUIVALENT<br>`tb_hdmi_video_encoder` · MODEL_EQUIVALENT<br>`tb_hdmi_7series_output_serdes` · MODEL_EQUIVALENT<br>`tb_hdmi_source_protocol_monitor` · MODEL_EQUIVALENT<br>`tb_cts_protocol_full_compliance` · MODEL_EQUIVALENT |
| 7-17 · Basic Protocol | in_scope | `tb_cts_dynamic_transitions_stress` · MODEL_EQUIVALENT<br>`tb_hdmi_packet_assembler` · MODEL_EQUIVALENT<br>`tb_hdmi_line_slot_scheduler` · MODEL_EQUIVALENT<br>`tb_hdmi_tmds_mode_mux` · MODEL_EQUIVALENT<br>`tb_hdmi_source_protocol_monitor` · MODEL_EQUIVALENT<br>`tb_hdmi_14b_cts_scoreboard` · MODEL_EQUIVALENT<br>`tb_cts_protocol_full_compliance` · MODEL_EQUIVALENT |
| 7-18 · Extended Control Period | in_scope | `tb_hdmi_source_protocol_monitor` · MODEL_EQUIVALENT<br>Serial and parallel checks cover the 32-character minimum ECP and 50 ms maximum spacing. Ordinary control is covered by 7-17. |
| 7-19 · Packet Types | in_scope | `tb_hdmi_packet_assembler` · MODEL_EQUIVALENT<br>`tb_hdmi_audio_packets` · MODEL_EQUIVALENT<br>`tb_hdmi_color_avi_infoframe` · MODEL_EQUIVALENT<br>`tb_hdmi_source_protocol_monitor` · MODEL_EQUIVALENT<br>`tb_cts_protocol_full_compliance` · MODEL_EQUIVALENT |
| 7-20 · Reserved | reserved_no_test | — |
| 7-21 · Minimum Format Support | in_scope | `tb_hdmi_video_timing_gen` · MODEL_EQUIVALENT<br>`tb_cts_protocol_full_compliance` · MODEL_EQUIVALENT |
| 7-22 · Additional Format Support | conditional_not_applicable | — |
| 7-23 · Pixel Encoding - RGB to RGB-only Sink | in_scope | `tb_hdmi_color_avi_infoframe` · MODEL_EQUIVALENT<br>`tb_hdmi_rgb_quantization` · MODEL_EQUIVALENT<br>`tb_cts_protocol_full_compliance` · MODEL_EQUIVALENT |
| 7-24 · Pixel Encoding - YCbCr to YCbCr Sink | in_scope_for_profile | `tb_hdmi_color_avi_infoframe` · MODEL_EQUIVALENT<br>`tb_cts_protocol_full_compliance` · MODEL_EQUIVALENT |
| 7-25 · Video Format Timing | in_scope | `tb_hdmi_video_timing_gen` · MODEL_EQUIVALENT<br>`tb_hdmi_four_mode_clocks` · MODEL_EQUIVALENT<br>`tb_cts_protocol_full_compliance` · MODEL_EQUIVALENT |
| 7-26 · Pixel Repetition | in_scope | `tb_hdmi_color_avi_infoframe` · MODEL_EQUIVALENT |
| 7-27 · AVI InfoFrame | in_scope | `tb_hdmi_color_avi_infoframe` · MODEL_EQUIVALENT<br>`tb_hdmi_packet_assembler` · MODEL_EQUIVALENT<br>`tb_hdmi_rgb_quantization` · MODEL_EQUIVALENT<br>`tb_cts_protocol_full_compliance` · MODEL_EQUIVALENT |
| 7-28 · IEC 60958/IEC 61937 | in_scope | `tb_cts_audio_async_drift_and_underflow` · MODEL_EQUIVALENT<br>`tb_hdmi_audio_packets` · MODEL_EQUIVALENT<br>`tb_hdmi_pcm_packet_source` · MODEL_EQUIVALENT<br>`tb_hdmi_pcm_profile_rates` · MODEL_EQUIVALENT<br>`tb_cts_protocol_full_compliance` · MODEL_EQUIVALENT |
| 7-29 · ACR | in_scope | `tb_hdmi_cts730_vic1_32k_2s_phase` · MODEL_EQUIVALENT<br>`tb_hdmi_cts730_vic1_44k1_2s_phase` · MODEL_EQUIVALENT<br>`tb_hdmi_cts730_vic1_10s_48k_phase` · MODEL_EQUIVALENT<br>32, 44.1 and 48 kHz windows cover selected 7-29 cases. Drift, starvation and stall recovery stress complement long ACR measurements. |
| 7-30 · Audio Sample Packet Jitter | in_scope | `tb_hdmi_cts730_vic1_192k_2s_phase` · MODEL_EQUIVALENT<br>`tb_hdmi_cts730_vic1_10s_48k_phase` · MODEL_EQUIVALENT<br>Selected VIC 1 cases use 192 and 48 kHz. Other modes are stress tests. |
| 7-31 · Audio InfoFrame | in_scope | `tb_hdmi_audio_packets` · MODEL_EQUIVALENT<br>`tb_hdmi_pcm_packet_source` · MODEL_EQUIVALENT |
| 7-32 · Audio Sample Packet Layout | in_scope | `tb_cts_audio_async_drift_and_underflow` · MODEL_EQUIVALENT<br>`tb_hdmi_audio_packets` · MODEL_EQUIVALENT<br>`tb_hdmi_pcm_packet_source` · MODEL_EQUIVALENT<br>`tb_cts_protocol_full_compliance` · MODEL_EQUIVALENT |
| 7-33 · Interoperability with DVI | in_scope | `tb_cts_dynamic_transitions_stress` · MODEL_EQUIVALENT<br>`tb_hdmi_tmds_mode_mux` · MODEL_EQUIVALENT<br>`tb_hdmi_mode_transition_ctrl` · MODEL_EQUIVALENT<br>`tb_hdmi_source_protocol_monitor` · MODEL_EQUIVALENT<br>`tb_cts_protocol_full_compliance` · MODEL_EQUIVALENT |
| 7-34 · Deep Color | conditional_skip | — |
| 7-35 · Gamut Metadata Transmission | conditional_skip | — |
| 7-36 · High-Bitrate Audio | conditional_skip | — |
| 7-37 · One Bit Audio | conditional_skip | — |
| 7-38 · 3D Video Format Timing | conditional_skip | — |
| 7-39 · 4K x 2K Video Format Timing | conditional_skip | — |
| 7-40 · Extended Colorimetry Transmission (without xvYCC) | conditional_skip | — |

## Phase 2 scenario logs

### `tb_hdmi_cts730_vic1_10s`

Recorded status **MODEL_EQUIVALENT**

```text
CTS730_RESULT PROFILE=0 VIC=1 SLOT_SPREAD=1 PCLK=25178571 H_TOTAL=800 AUDIO_RATE=48000 N=6144 EXPECTED_CTS=25179 Ts_s=10.099920 n=484799 Fs_actual_Hz=48000.279 accepted_total=484819 accepted_in_Ts=484800 transmitted_in_Ts=484799 transmitted_total=484819 pending=0 ACR_in_Ts=10100 ACR_total=10101 ACR_mean_interval_us=999.992171 ACR_actual_Hz=1000.007829 ACR_expected_Hz=1000.005812 ACR_rate_ppm=2.017 CTS_mean_ppm=22.850 ACR_value_errors=0 AVI=606 AudioInfo=606 underflow=0 input_drop=0 seq_errors=0 frame_marker_errors=0 maxgap_cycles=896 line_prepares=317880 sample_packets=390462 packet_samples_1=296125 packet_samples_2=94337 packet_samples_3=0 packet_samples_4=0 secondary_sample_packets=73184 Tmin_us=-37.021076 Tmax_us=15.966997 peak_deviation_us=26.494037 limit_us=52.606262 drain_timeout=60
CTS730_PASS: profile=0 VIC=1 peak_us=26.494037 limit_us=52.606262 CTS_mean_ppm=22.850 ACR_interval_ppm=2.017
```

### `tb_hdmi_cts730_vic4_2s`

Recorded status **MODEL_EQUIVALENT**

```text
CTS730_RESULT PROFILE=1 VIC=4 SLOT_SPREAD=1 PCLK=74250000 H_TOTAL=1650 AUDIO_RATE=48000 N=6144 EXPECTED_CTS=74250 Ts_s=2.099998 n=100800 Fs_actual_Hz=48000.048 accepted_total=100806 accepted_in_Ts=100800 transmitted_in_Ts=100800 transmitted_total=100806 pending=0 ACR_in_Ts=2100 ACR_total=2101 ACR_mean_interval_us=999.999000 ACR_actual_Hz=1000.001000 ACR_expected_Hz=1000.001000 ACR_rate_ppm=-0.000 CTS_mean_ppm=1.000 ACR_value_errors=0 AVI=127 AudioInfo=127 underflow=0 input_drop=0 seq_errors=0 frame_marker_errors=0 maxgap_cycles=2994 line_prepares=94500 sample_packets=100800 packet_samples_1=100800 packet_samples_2=0 packet_samples_3=0 packet_samples_4=0 secondary_sample_packets=18890 Tmin_us=-7.661609 Tmax_us=12.499988 peak_deviation_us=10.080798 limit_us=43.055535 drain_timeout=0
CTS730_PASS: profile=1 VIC=4 peak_us=10.080798 limit_us=43.055535 CTS_mean_ppm=1.000 ACR_interval_ppm=-0.000
```

### `tb_hdmi_cts730_vic34_2s`

Recorded status **Running**

### `tb_hdmi_cts730_vic16_2s`

Recorded status **Pending**

### `tb_hdmi_cts730_vic1_async_2s`

Recorded status **Pending**

### `tb_hdmi_cts730_tone_480p60_1khz`

Recorded status **MODEL_EQUIVALENT**

```text
TEST_PASS: tb_hdmi_cts730_tone_480p60
```

### `tb_hdmi_cts730_vic1_32k_2s`

Recorded status **Pending**

### `tb_hdmi_cts730_vic1_44k1_2s`

Recorded status **Pending**

### `tb_hdmi_cts730_vic1_192k_2s`

Recorded status **Pending**

### `tb_hdmi_source_protocol_monitor`

Recorded status **MODEL_EQUIVALENT**

```text
MODEL_EQUIVALENT_SERIAL_DVI_PASS: control=225600 video=613766
MODEL_EQUIVALENT_SERIAL_TIMING_PASS: HDMI=0 VIC1 640x480 total=800x525 HS=96/0 VS=2/0 pixels=613766 control_min=160 ECP_gap=36800 AVI_gap=0 AudioInfo_gap=0
MODEL_EQUIVALENT_SERIAL_HDMI_PASS: VIC1 islands=1991 BCH_packets=1991 AVI=4 audio=4/1932/51
MODEL_EQUIVALENT_PROFILE_PASS: VIC1 observed_window=1258928 TPIXEL (50ms nominal), islands=1991 AVI=4 audio(info/sample/ACR)=4/1932/51 BCH=1991 ECP(min=32 first=32 gap=1600 tail=462) TPIXEL
MODEL_EQUIVALENT_SERIAL_TIMING_PASS: HDMI=1 VIC1 640x480 total=800x525 HS=96/0 VS=2/0 pixels=923261 control_min=12 ECP_gap=1600 AVI_gap=420000 AudioInfo_gap=420000
MODEL_EQUIVALENT_SERIAL_HDMI_PASS: VIC4 islands=2462 BCH_packets=2462 AVI=4 audio=4/2403/51
MODEL_EQUIVALENT_PROFILE_PASS: VIC4 observed_window=3712500 TPIXEL (50ms nominal), islands=2462 AVI=4 audio(info/sample/ACR)=4/2403/51 BCH=2462 ECP(min=32 first=32 gap=1650 tail=28) TPIXEL
MODEL_EQUIVALENT_SERIAL_TIMING_PASS: HDMI=1 VIC4 1280x720 total=1650x750 HS=40/1 VS=5/1 pixels=2769920 control_min=12 ECP_gap=1650 AVI_gap=1237500 AudioInfo_gap=1237500
MODEL_EQUIVALENT_SERIAL_HDMI_PASS: VIC34 islands=2677 BCH_packets=2677 AVI=3 audio=3/2604/67
MODEL_EQUIVALENT_PROFILE_PASS: VIC34 observed_window=3712500 TPIXEL (50ms nominal), islands=2677 AVI=3 audio(info/sample/ACR)=3/2604/67 BCH=2677 ECP(min=32 first=32 gap=2200 tail=6) TPIXEL
MODEL_EQUIVALENT_SERIAL_TIMING_PASS: HDMI=1 VIC34 1920x1080 total=2200x1125 HS=44/1 VS=5/1 pixels=4154880 control_min=12 ECP_gap=2200 AVI_gap=2475000 AudioInfo_gap=2475000
MODEL_EQUIVALENT_SERIAL_HDMI_PASS: VIC16 islands=2461 BCH_packets=2461 AVI=4 audio=4/2402/51
MODEL_EQUIVALENT_PROFILE_PASS: VIC16 observed_window=7425000 TPIXEL (50ms nominal), islands=2461 AVI=4 audio(info/sample/ACR)=4/2402/51 BCH=2461 ECP(min=32 first=32 gap=4400 tail=56) TPIXEL
MODEL_EQUIVALENT_SERIAL_TIMING_PASS: HDMI=1 VIC16 1920x1080 total=2200x1125 HS=44/1 VS=5/1 pixels=6228480 control_min=12 ECP_gap=4400 AVI_gap=2475000 AudioInfo_gap=2475000
MODEL_EQUIVALENT_PASS: independent TMDS symbol, packet/BCH, HDMI/DVI, AVI quantization, ECP, serialized-lane checks; not official HDMI CTS
```

### `tb_hdmi_14b_cts_scoreboard`

Recorded status **MODEL_EQUIVALENT**

```text
TEST_PASS: hdmi_14b_cts_scoreboard
```

### `tb_cts_audio_async_drift_and_underflow`

Recorded status **MODEL_EQUIVALENT**

```text
CTS_AUDIO_DRIFT: target_ppm=-500 input_ppm=-500.77 output_ppm=-586.75 samples=2048 ACR=43
CTS_AUDIO_DRIFT: target_ppm=500 input_ppm=498.15 output_ppm=157.97 samples=2048 ACR=43
CTS_AUDIO_DRIFT: target_ppm=1000 input_ppm=1000.71 output_ppm=903.80 samples=2048 ACR=42
TEST_PASS: async PCM drift, FIFO underflow and full recovery, samples=6200 ACR=129 underflow=2 full_stall_cycles=2485
```

### `tb_cts_dynamic_transitions_stress`

Recorded status **MODEL_EQUIVALENT**

```text
CTS_DYNAMIC_WINDOW boot 480p60 HDMI profile=0 t_pixel=39.7170 ns lock=1 errors=0 control=16969 video=30720/48 islands=105 packets=105 AVI=4/VIC1 audio=4/94/3
CTS_DYNAMIC_WINDOW 720p60 HDMI profile=1 t_pixel=13.4680 ns lock=1 errors=0 control=43460 video=60163/48 islands=80 packets=80 AVI=4/VIC4 audio=4/70/2
CTS_DYNAMIC_WINDOW 720p60 DVI profile=1 t_pixel=13.4680 ns lock=1 errors=0 control=47456 video=61440/0 islands=0 packets=0 AVI=0/VIC0 audio=0/0/0
CTS_DYNAMIC_WINDOW 720p60 HDMI after DVI profile=1 t_pixel=13.4680 ns lock=1 errors=0 control=43412 video=61440/48 islands=81 packets=81 AVI=4/VIC4 audio=4/71/2
CTS_DYNAMIC_WINDOW 1080p30 HDMI profile=2 t_pixel=13.4680 ns lock=1 errors=0 control=48864 video=90243/48 islands=84 packets=84 AVI=4/VIC34 audio=4/74/2
CTS_DYNAMIC_WINDOW 1080p60 HDMI profile=3 t_pixel=6.7340 ns lock=1 errors=0 control=50140 video=90243/48 islands=55 packets=55 AVI=4/VIC16 audio=4/46/1
CTS_DYNAMIC_WINDOW return 480p60 HDMI profile=0 t_pixel=39.7160 ns lock=1 errors=0 control=16969 video=30720/48 islands=105 packets=105 AVI=4/VIC1 audio=4/94/3
CTS_DYNAMIC_INTENTIONAL_STOP failure=WAIT_LOCK serial_edges=0 active=0
CTS_DYNAMIC_WINDOW recovered 720p60 HDMI profile=1 t_pixel=13.4680 ns lock=1 errors=0 control=43460 video=60163/48 islands=80 packets=80 AVI=4/VIC4 audio=4/70/2
TEST_PASS: cts_dynamic_transitions_stress changes=4 HDMI/DVI lock_timeout_retry=1
```

### `tb_cts_protocol_full_compliance`

Recorded status **MODEL_EQUIVALENT**

```text
CTS_MATRIX_CASE_PASS id=0 VIC=1 mode=DVI rate=0 pixels=4800 lock=1 errors=0 control=944 video=3200 periods=0 islands=0 packets=0 AVI=0 AudioInfo=0 AudioSample=0 ACR=0 fields_bad=0 pixels_bad=0 vectors=111 PCM=0 IEC_Fs=0
CTS_MATRIX_CASE_PASS id=1 VIC=1 mode=HDMI_RGB rate=32000 pixels=23104 lock=1 errors=0 control=2870 video=17920 periods=28 islands=30 packets=31 AVI=1 AudioInfo=1 AudioSample=28 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=2 VIC=1 mode=HDMI_RGB rate=44100 pixels=16752 lock=1 errors=0 control=1894 video=12800 periods=20 islands=26 packets=27 AVI=1 AudioInfo=1 AudioSample=24 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=3 VIC=1 mode=HDMI_RGB rate=48000 pixels=15904 lock=1 errors=0 control=1784 video=12160 periods=19 islands=24 packets=25 AVI=1 AudioInfo=1 AudioSample=22 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=4 VIC=1 mode=HDMI_RGB rate=96000 pixels=8704 lock=1 errors=0 control=874 video=6400 periods=10 islands=14 packets=15 AVI=1 AudioInfo=1 AudioSample=12 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=30 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=5 VIC=1 mode=HDMI_RGB rate=192000 pixels=4800 lock=1 errors=0 control=308 video=3200 periods=5 islands=12 packets=13 AVI=1 AudioInfo=1 AudioSample=10 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=31 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=6 VIC=1 mode=HDMI_YCBCR444_LIMITED rate=32000 pixels=23104 lock=1 errors=0 control=2870 video=17920 periods=28 islands=30 packets=31 AVI=1 AudioInfo=1 AudioSample=28 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=7 VIC=1 mode=HDMI_YCBCR444_LIMITED rate=44100 pixels=16752 lock=1 errors=0 control=1894 video=12800 periods=20 islands=26 packets=27 AVI=1 AudioInfo=1 AudioSample=24 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=8 VIC=1 mode=HDMI_YCBCR444_LIMITED rate=48000 pixels=15904 lock=1 errors=0 control=1784 video=12160 periods=19 islands=24 packets=25 AVI=1 AudioInfo=1 AudioSample=22 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=9 VIC=1 mode=HDMI_YCBCR444_LIMITED rate=96000 pixels=8704 lock=1 errors=0 control=874 video=6400 periods=10 islands=14 packets=15 AVI=1 AudioInfo=1 AudioSample=12 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=30 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=10 VIC=1 mode=HDMI_YCBCR444_LIMITED rate=192000 pixels=4800 lock=1 errors=0 control=308 video=3200 periods=5 islands=12 packets=13 AVI=1 AudioInfo=1 AudioSample=10 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=31 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=11 VIC=1 mode=HDMI_YCBCR444_FULL rate=32000 pixels=23104 lock=1 errors=0 control=2870 video=17920 periods=28 islands=30 packets=31 AVI=1 AudioInfo=1 AudioSample=28 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=12 VIC=1 mode=HDMI_YCBCR444_FULL rate=44100 pixels=16752 lock=1 errors=0 control=1894 video=12800 periods=20 islands=26 packets=27 AVI=1 AudioInfo=1 AudioSample=24 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=13 VIC=1 mode=HDMI_YCBCR444_FULL rate=48000 pixels=15904 lock=1 errors=0 control=1784 video=12160 periods=19 islands=24 packets=25 AVI=1 AudioInfo=1 AudioSample=22 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=14 VIC=1 mode=HDMI_YCBCR444_FULL rate=96000 pixels=8704 lock=1 errors=0 control=874 video=6400 periods=10 islands=14 packets=15 AVI=1 AudioInfo=1 AudioSample=12 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=30 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=15 VIC=1 mode=HDMI_YCBCR444_FULL rate=192000 pixels=4800 lock=1 errors=0 control=308 video=3200 periods=5 islands=12 packets=13 AVI=1 AudioInfo=1 AudioSample=10 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=31 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=16 VIC=4 mode=DVI rate=0 pixels=9900 lock=1 errors=0 control=2204 video=6400 periods=0 islands=0 packets=0 AVI=0 AudioInfo=0 AudioSample=0 ACR=0 fields_bad=0 pixels_bad=0 vectors=111 PCM=0 IEC_Fs=0
CTS_MATRIX_CASE_PASS id=17 VIC=4 mode=HDMI_RGB rate=32000 pixels=67344 lock=1 errors=0 control=12976 video=51200 periods=40 islands=30 packets=31 AVI=1 AudioInfo=1 AudioSample=28 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=18 VIC=4 mode=HDMI_RGB rate=44100 pixels=49194 lock=1 errors=0 control=9016 video=37120 periods=29 islands=30 packets=31 AVI=1 AudioInfo=1 AudioSample=28 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=19 VIC=4 mode=HDMI_RGB rate=48000 pixels=45894 lock=1 errors=0 control=8340 video=34560 periods=27 islands=29 packets=30 AVI=1 AudioInfo=1 AudioSample=27 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=20 VIC=4 mode=HDMI_RGB rate=96000 pixels=24444 lock=1 errors=0 control=4100 video=17920 periods=14 islands=19 packets=20 AVI=1 AudioInfo=1 AudioSample=17 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=29 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=21 VIC=4 mode=HDMI_RGB rate=192000 pixels=12894 lock=1 errors=0 control=1800 video=8960 periods=7 islands=14 packets=15 AVI=1 AudioInfo=1 AudioSample=12 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=29 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=22 VIC=4 mode=HDMI_YCBCR444_LIMITED rate=32000 pixels=67344 lock=1 errors=0 control=12976 video=51200 periods=40 islands=30 packets=31 AVI=1 AudioInfo=1 AudioSample=28 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=23 VIC=4 mode=HDMI_YCBCR444_LIMITED rate=44100 pixels=49194 lock=1 errors=0 control=9016 video=37120 periods=29 islands=30 packets=31 AVI=1 AudioInfo=1 AudioSample=28 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=24 VIC=4 mode=HDMI_YCBCR444_LIMITED rate=48000 pixels=45894 lock=1 errors=0 control=8340 video=34560 periods=27 islands=29 packets=30 AVI=1 AudioInfo=1 AudioSample=27 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=25 VIC=4 mode=HDMI_YCBCR444_LIMITED rate=96000 pixels=24444 lock=1 errors=0 control=4100 video=17920 periods=14 islands=19 packets=20 AVI=1 AudioInfo=1 AudioSample=17 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=29 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=26 VIC=4 mode=HDMI_YCBCR444_LIMITED rate=192000 pixels=12894 lock=1 errors=0 control=1800 video=8960 periods=7 islands=14 packets=15 AVI=1 AudioInfo=1 AudioSample=12 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=29 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=27 VIC=4 mode=HDMI_YCBCR444_FULL rate=32000 pixels=67344 lock=1 errors=0 control=12976 video=51200 periods=40 islands=30 packets=31 AVI=1 AudioInfo=1 AudioSample=28 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=28 VIC=4 mode=HDMI_YCBCR444_FULL rate=44100 pixels=49194 lock=1 errors=0 control=9016 video=37120 periods=29 islands=30 packets=31 AVI=1 AudioInfo=1 AudioSample=28 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=29 VIC=4 mode=HDMI_YCBCR444_FULL rate=48000 pixels=45894 lock=1 errors=0 control=8340 video=34560 periods=27 islands=29 packets=30 AVI=1 AudioInfo=1 AudioSample=27 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=30 VIC=4 mode=HDMI_YCBCR444_FULL rate=96000 pixels=24444 lock=1 errors=0 control=4100 video=17920 periods=14 islands=19 packets=20 AVI=1 AudioInfo=1 AudioSample=17 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=29 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=31 VIC=4 mode=HDMI_YCBCR444_FULL rate=192000 pixels=12894 lock=1 errors=0 control=1800 video=8960 periods=7 islands=14 packets=15 AVI=1 AudioInfo=1 AudioSample=12 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=29 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=32 VIC=34 mode=DVI rate=0 pixels=13200 lock=1 errors=0 control=1664 video=9600 periods=0 islands=0 packets=0 AVI=0 AudioInfo=0 AudioSample=0 ACR=0 fields_bad=0 pixels_bad=0 vectors=111 PCM=0 IEC_Fs=0
CTS_MATRIX_CASE_PASS id=33 VIC=34 mode=HDMI_RGB rate=32000 pixels=67984 lock=1 errors=0 control=6698 video=57600 periods=30 islands=30 packets=31 AVI=1 AudioInfo=1 AudioSample=28 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=34 VIC=34 mode=HDMI_RGB rate=44100 pixels=50384 lock=1 errors=0 control=4714 video=42240 periods=22 islands=26 packets=27 AVI=1 AudioInfo=1 AudioSample=24 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=35 VIC=34 mode=HDMI_RGB rate=48000 pixels=45984 lock=1 errors=0 control=4218 video=38400 periods=20 islands=25 packets=26 AVI=1 AudioInfo=1 AudioSample=23 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=36 VIC=34 mode=HDMI_RGB rate=96000 pixels=23984 lock=1 errors=0 control=2002 video=19200 periods=10 islands=14 packets=15 AVI=1 AudioInfo=1 AudioSample=12 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=37 VIC=34 mode=HDMI_RGB rate=192000 pixels=13200 lock=1 errors=0 control=954 video=9600 periods=5 islands=13 packets=13 AVI=1 AudioInfo=1 AudioSample=10 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=38 VIC=34 mode=HDMI_YCBCR444_LIMITED rate=32000 pixels=67984 lock=1 errors=0 control=6698 video=57600 periods=30 islands=30 packets=31 AVI=1 AudioInfo=1 AudioSample=28 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=39 VIC=34 mode=HDMI_YCBCR444_LIMITED rate=44100 pixels=50384 lock=1 errors=0 control=4714 video=42240 periods=22 islands=26 packets=27 AVI=1 AudioInfo=1 AudioSample=24 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=40 VIC=34 mode=HDMI_YCBCR444_LIMITED rate=48000 pixels=45984 lock=1 errors=0 control=4218 video=38400 periods=20 islands=25 packets=26 AVI=1 AudioInfo=1 AudioSample=23 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=41 VIC=34 mode=HDMI_YCBCR444_LIMITED rate=96000 pixels=23984 lock=1 errors=0 control=2002 video=19200 periods=10 islands=14 packets=15 AVI=1 AudioInfo=1 AudioSample=12 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=42 VIC=34 mode=HDMI_YCBCR444_LIMITED rate=192000 pixels=13200 lock=1 errors=0 control=954 video=9600 periods=5 islands=13 packets=13 AVI=1 AudioInfo=1 AudioSample=10 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=43 VIC=34 mode=HDMI_YCBCR444_FULL rate=32000 pixels=67984 lock=1 errors=0 control=6698 video=57600 periods=30 islands=30 packets=31 AVI=1 AudioInfo=1 AudioSample=28 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=44 VIC=34 mode=HDMI_YCBCR444_FULL rate=44100 pixels=50384 lock=1 errors=0 control=4714 video=42240 periods=22 islands=26 packets=27 AVI=1 AudioInfo=1 AudioSample=24 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=45 VIC=34 mode=HDMI_YCBCR444_FULL rate=48000 pixels=45984 lock=1 errors=0 control=4218 video=38400 periods=20 islands=25 packets=26 AVI=1 AudioInfo=1 AudioSample=23 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=46 VIC=34 mode=HDMI_YCBCR444_FULL rate=96000 pixels=23984 lock=1 errors=0 control=2002 video=19200 periods=10 islands=14 packets=15 AVI=1 AudioInfo=1 AudioSample=12 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=47 VIC=34 mode=HDMI_YCBCR444_FULL rate=192000 pixels=13200 lock=1 errors=0 control=954 video=9600 periods=5 islands=13 packets=13 AVI=1 AudioInfo=1 AudioSample=10 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=48 VIC=16 mode=DVI rate=0 pixels=13200 lock=1 errors=0 control=1664 video=9600 periods=0 islands=0 packets=0 AVI=0 AudioInfo=0 AudioSample=0 ACR=0 fields_bad=0 pixels_bad=0 vectors=111 PCM=0 IEC_Fs=0
CTS_MATRIX_CASE_PASS id=49 VIC=16 mode=HDMI_RGB rate=32000 pixels=133984 lock=1 errors=0 control=14798 video=115200 periods=60 islands=30 packets=31 AVI=1 AudioInfo=1 AudioSample=28 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=50 VIC=16 mode=HDMI_RGB rate=44100 pixels=96584 lock=1 errors=0 control=10208 video=82560 periods=43 islands=30 packets=31 AVI=1 AudioInfo=1 AudioSample=28 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=51 VIC=16 mode=HDMI_RGB rate=48000 pixels=89984 lock=1 errors=0 control=9398 video=76800 periods=40 islands=30 packets=31 AVI=1 AudioInfo=1 AudioSample=28 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=52 VIC=16 mode=HDMI_RGB rate=96000 pixels=45984 lock=1 errors=0 control=4218 video=38400 periods=20 islands=25 packets=26 AVI=1 AudioInfo=1 AudioSample=23 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=53 VIC=16 mode=HDMI_RGB rate=192000 pixels=23984 lock=1 errors=0 control=2002 video=19200 periods=10 islands=14 packets=15 AVI=1 AudioInfo=1 AudioSample=12 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=54 VIC=16 mode=HDMI_YCBCR444_LIMITED rate=32000 pixels=133984 lock=1 errors=0 control=14798 video=115200 periods=60 islands=30 packets=31 AVI=1 AudioInfo=1 AudioSample=28 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=55 VIC=16 mode=HDMI_YCBCR444_LIMITED rate=44100 pixels=96584 lock=1 errors=0 control=10208 video=82560 periods=43 islands=30 packets=31 AVI=1 AudioInfo=1 AudioSample=28 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=56 VIC=16 mode=HDMI_YCBCR444_LIMITED rate=48000 pixels=89984 lock=1 errors=0 control=9398 video=76800 periods=40 islands=30 packets=31 AVI=1 AudioInfo=1 AudioSample=28 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=57 VIC=16 mode=HDMI_YCBCR444_LIMITED rate=96000 pixels=45984 lock=1 errors=0 control=4218 video=38400 periods=20 islands=25 packets=26 AVI=1 AudioInfo=1 AudioSample=23 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=58 VIC=16 mode=HDMI_YCBCR444_LIMITED rate=192000 pixels=23984 lock=1 errors=0 control=2002 video=19200 periods=10 islands=14 packets=15 AVI=1 AudioInfo=1 AudioSample=12 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=59 VIC=16 mode=HDMI_YCBCR444_FULL rate=32000 pixels=133984 lock=1 errors=0 control=14798 video=115200 periods=60 islands=30 packets=31 AVI=1 AudioInfo=1 AudioSample=28 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=60 VIC=16 mode=HDMI_YCBCR444_FULL rate=44100 pixels=96584 lock=1 errors=0 control=10208 video=82560 periods=43 islands=30 packets=31 AVI=1 AudioInfo=1 AudioSample=28 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=61 VIC=16 mode=HDMI_YCBCR444_FULL rate=48000 pixels=89984 lock=1 errors=0 control=9398 video=76800 periods=40 islands=30 packets=31 AVI=1 AudioInfo=1 AudioSample=28 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=62 VIC=16 mode=HDMI_YCBCR444_FULL rate=96000 pixels=45984 lock=1 errors=0 control=4218 video=38400 periods=20 islands=25 packets=26 AVI=1 AudioInfo=1 AudioSample=23 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_CASE_PASS id=63 VIC=16 mode=HDMI_YCBCR444_FULL rate=192000 pixels=23984 lock=1 errors=0 control=2002 video=19200 periods=10 islands=14 packets=15 AVI=1 AudioInfo=1 AudioSample=12 ACR=1 fields_bad=0 pixels_bad=0 vectors=111 PCM=28 IEC_Fs=1
CTS_MATRIX_COVERAGE selected=64 completed=64 passed=64 total=64 pass_mask=ffffffffffffffff
TEST_PASS: tb_cts_protocol_full_compliance
```

### `tb_hdmi_cts730_vic1_96k_2s`

Recorded status **Pending**

### `tb_hdmi_cts730_vic1_192k_2s_fixed`

Recorded status **Pending**

### `tb_hdmi_cts730_vic1_192k_2s_spread`

Recorded status **Pending**

### `tb_hdmi_cts730_vic1_48k_2s_fixed`

Recorded status **Pending**

### `tb_hdmi_cts730_vic1_48k_2s_spread`

Recorded status **Pending**

### `tb_hdmi_cts730_vic1_32k_2s_phase`

Recorded status **MODEL_EQUIVALENT**

```text
CTS730_RESULT PROFILE=0 VIC=1 SLOT_SPREAD=1 PCLK=25178571 H_TOTAL=800 AUDIO_RATE=32000 N=4096 EXPECTED_CTS=25179 Ts_s=2.099983 n=67200 Fs_actual_Hz=32000.252 accepted_total=67212 accepted_in_Ts=67200 transmitted_in_Ts=67200 transmitted_total=67212 pending=0 ACR_in_Ts=2100 ACR_total=2101 ACR_mean_interval_us=999.987953 ACR_actual_Hz=1000.012047 ACR_expected_Hz=1000.007876 ACR_rate_ppm=4.171 CTS_mean_ppm=24.915 ACR_value_errors=0 AVI=126 AudioInfo=126 underflow=0 input_drop=0 seq_errors=0 frame_marker_errors=0 maxgap_cycles=848 line_prepares=66094 sample_packets=67200 packet_samples_1=67200 packet_samples_2=0 packet_samples_3=0 packet_samples_4=0 secondary_sample_packets=9990 Tmin_us=-5.726099 Tmax_us=22.378079 peak_deviation_us=14.052089 limit_us=63.022804 drain_timeout=0
CTS730_PASS: profile=0 VIC=1 peak_us=14.052089 limit_us=63.022804 CTS_mean_ppm=24.915 ACR_interval_ppm=4.171
```

### `tb_hdmi_cts730_vic1_44k1_2s_phase`

Recorded status **MODEL_EQUIVALENT**

```text
CTS730_RESULT PROFILE=0 VIC=1 SLOT_SPREAD=1 PCLK=25178571 H_TOTAL=800 AUDIO_RATE=44100 N=6272 EXPECTED_CTS=27976 Ts_s=2.099983 n=92611 Fs_actual_Hz=44100.824 accepted_total=92627 accepted_in_Ts=92610 transmitted_in_Ts=92611 transmitted_total=92627 pending=0 ACR_in_Ts=1890 ACR_total=1891 ACR_mean_interval_us=1111.106085 ACR_actual_Hz=900.004071 ACR_expected_Hz=900.016807 ACR_rate_ppm=-14.151 CTS_mean_ppm=11.883 ACR_value_errors=0 AVI=126 AudioInfo=126 underflow=0 input_drop=0 seq_errors=0 frame_marker_errors=0 maxgap_cycles=896 line_prepares=66094 sample_packets=79718 packet_samples_1=66825 packet_samples_2=12893 packet_samples_3=0 packet_samples_4=0 secondary_sample_packets=13741 Tmin_us=-26.455205 Tmax_us=27.921699 peak_deviation_us=27.188452 limit_us=54.448364 drain_timeout=0
CTS730_PASS: profile=0 VIC=1 peak_us=27.188452 limit_us=54.448364 CTS_mean_ppm=11.883 ACR_interval_ppm=-14.151
```

### `tb_hdmi_cts730_vic1_48k_2s_phase`

Recorded status **MODEL_EQUIVALENT**

```text
CTS730_RESULT PROFILE=0 VIC=1 SLOT_SPREAD=1 PCLK=25178571 H_TOTAL=800 AUDIO_RATE=48000 N=6144 EXPECTED_CTS=25179 Ts_s=2.099983 n=100800 Fs_actual_Hz=48000.378 accepted_total=100819 accepted_in_Ts=100800 transmitted_in_Ts=100800 transmitted_total=100819 pending=0 ACR_in_Ts=2100 ACR_total=2101 ACR_mean_interval_us=999.987953 ACR_actual_Hz=1000.012047 ACR_expected_Hz=1000.007876 ACR_rate_ppm=4.171 CTS_mean_ppm=24.915 ACR_value_errors=0 AVI=126 AudioInfo=126 underflow=0 input_drop=0 seq_errors=0 frame_marker_errors=0 maxgap_cycles=848 line_prepares=66094 sample_packets=81187 packet_samples_1=61574 packet_samples_2=19613 packet_samples_3=0 packet_samples_4=0 secondary_sample_packets=15219 Tmin_us=-16.222351 Tmax_us=16.165830 peak_deviation_us=16.194090 limit_us=52.606219 drain_timeout=628
CTS730_PASS: profile=0 VIC=1 peak_us=16.194090 limit_us=52.606219 CTS_mean_ppm=24.915 ACR_interval_ppm=4.171
```

### `tb_hdmi_cts730_vic1_96k_2s_phase`

Recorded status **MODEL_EQUIVALENT**

```text
CTS730_RESULT PROFILE=0 VIC=1 SLOT_SPREAD=1 PCLK=25178571 H_TOTAL=800 AUDIO_RATE=96000 N=12288 EXPECTED_CTS=25179 Ts_s=2.099983 n=201601 Fs_actual_Hz=96001.232 accepted_total=201638 accepted_in_Ts=201600 transmitted_in_Ts=201601 transmitted_total=201638 pending=0 ACR_in_Ts=2100 ACR_total=2101 ACR_mean_interval_us=999.987953 ACR_actual_Hz=1000.012047 ACR_expected_Hz=1000.012836 ACR_rate_ppm=-0.789 CTS_mean_ppm=29.875 ACR_value_errors=0 AVI=126 AudioInfo=126 underflow=0 input_drop=0 seq_errors=0 frame_marker_errors=0 maxgap_cycles=800 line_prepares=66094 sample_packets=95776 packet_samples_1=29682 packet_samples_2=26368 packet_samples_3=39721 packet_samples_4=5 secondary_sample_packets=29933 Tmin_us=-26.537266 Tmax_us=15.317500 peak_deviation_us=20.927383 limit_us=42.189583 drain_timeout=626
CTS730_PASS: profile=0 VIC=1 peak_us=20.927383 limit_us=42.189583 CTS_mean_ppm=29.875 ACR_interval_ppm=-0.789
```

### `tb_hdmi_cts730_vic1_192k_2s_phase`

Recorded status **MODEL_EQUIVALENT**

```text
CTS730_RESULT PROFILE=0 VIC=1 SLOT_SPREAD=1 PCLK=25178571 H_TOTAL=800 AUDIO_RATE=192000 N=24576 EXPECTED_CTS=25179 Ts_s=2.099983 n=403202 Fs_actual_Hz=192002.465 accepted_total=403276 accepted_in_Ts=403200 transmitted_in_Ts=403202 transmitted_total=403276 pending=0 ACR_in_Ts=2100 ACR_total=2101 ACR_mean_interval_us=999.987953 ACR_actual_Hz=1000.012047 ACR_expected_Hz=1000.012836 ACR_rate_ppm=-0.789 CTS_mean_ppm=29.875 ACR_value_errors=0 AVI=126 AudioInfo=126 underflow=0 input_drop=0 seq_errors=0 frame_marker_errors=0 maxgap_cycles=800 line_prepares=66094 sample_packets=156896 packet_samples_1=43162 packet_samples_2=47359 packet_samples_3=178 packet_samples_4=66197 secondary_sample_packets=90802 Tmin_us=-26.533744 Tmax_us=21.883294 peak_deviation_us=24.208519 limit_us=36.981317 drain_timeout=626
CTS730_PASS: profile=0 VIC=1 peak_us=24.208519 limit_us=36.981317 CTS_mean_ppm=29.875 ACR_interval_ppm=-0.789
```

### `tb_hdmi_cts730_vic1_10s_48k_phase`

Recorded status **MODEL_EQUIVALENT**

```text
CTS730_RESULT PROFILE=0 VIC=1 SLOT_SPREAD=1 PCLK=25178571 H_TOTAL=800 AUDIO_RATE=48000 N=6144 EXPECTED_CTS=25179 Ts_s=10.099920 n=484799 Fs_actual_Hz=48000.279 accepted_total=484819 accepted_in_Ts=484800 transmitted_in_Ts=484799 transmitted_total=484819 pending=0 ACR_in_Ts=10100 ACR_total=10101 ACR_mean_interval_us=999.992171 ACR_actual_Hz=1000.007829 ACR_expected_Hz=1000.005812 ACR_rate_ppm=2.017 CTS_mean_ppm=22.850 ACR_value_errors=0 AVI=606 AudioInfo=606 underflow=0 input_drop=0 seq_errors=0 frame_marker_errors=0 maxgap_cycles=896 line_prepares=317880 sample_packets=389254 packet_samples_1=293709 packet_samples_2=95545 packet_samples_3=0 packet_samples_4=0 secondary_sample_packets=71976 Tmin_us=-36.948477 Tmax_us=15.966997 peak_deviation_us=26.457737 limit_us=52.606262 drain_timeout=58
CTS730_PASS: profile=0 VIC=1 peak_us=26.457737 limit_us=52.606262 CTS_mean_ppm=22.850 ACR_interval_ppm=2.017
```

### `tb_hdmi_cts730_vic4_192k_2s_phase`

Recorded status **MODEL_EQUIVALENT**

```text
CTS730_RESULT PROFILE=1 VIC=4 SLOT_SPREAD=1 PCLK=74250000 H_TOTAL=1650 AUDIO_RATE=192000 N=24576 EXPECTED_CTS=74250 Ts_s=2.099998 n=403200 Fs_actual_Hz=192000.192 accepted_total=403225 accepted_in_Ts=403200 transmitted_in_Ts=403200 transmitted_total=403225 pending=0 ACR_in_Ts=2100 ACR_total=2101 ACR_mean_interval_us=999.999000 ACR_actual_Hz=1000.001000 ACR_expected_Hz=1000.001000 ACR_rate_ppm=-0.000 CTS_mean_ppm=1.000 ACR_value_errors=0 AVI=127 AudioInfo=127 underflow=0 input_drop=0 seq_errors=0 frame_marker_errors=0 maxgap_cycles=1650 line_prepares=94500 sample_packets=176390 packet_samples_1=81890 packet_samples_2=0 packet_samples_3=56690 packet_samples_4=37810 secondary_sample_packets=81890 Tmin_us=-0.347222 Tmax_us=21.920433 peak_deviation_us=11.133827 limit_us=27.430550 drain_timeout=0
CTS730_PASS: profile=1 VIC=4 peak_us=11.133827 limit_us=27.430550 CTS_mean_ppm=1.000 ACR_interval_ppm=-0.000
```

### `tb_hdmi_cts730_vic34_192k_2s_phase`

Recorded status **MODEL_EQUIVALENT**

```text
CTS730_RESULT PROFILE=2 VIC=34 SLOT_SPREAD=1 PCLK=74250000 H_TOTAL=2200 AUDIO_RATE=192000 N=24576 EXPECTED_CTS=74250 Ts_s=2.099998 n=403200 Fs_actual_Hz=192000.192 accepted_total=403225 accepted_in_Ts=403200 transmitted_in_Ts=403200 transmitted_total=403225 pending=0 ACR_in_Ts=2100 ACR_total=2101 ACR_mean_interval_us=999.995471 ACR_actual_Hz=1000.004529 ACR_expected_Hz=1000.001000 ACR_rate_ppm=3.529 CTS_mean_ppm=1.000 ACR_value_errors=0 AVI=64 AudioInfo=64 underflow=0 input_drop=0 seq_errors=0 frame_marker_errors=0 maxgap_cycles=2200 line_prepares=70875 sample_packets=161556 packet_samples_1=61727 packet_samples_2=28889 packet_samples_3=65 packet_samples_4=70875 secondary_sample_packets=90681 Tmin_us=-21.743665 Tmax_us=11.689803 peak_deviation_us=16.716734 limit_us=34.837958 drain_timeout=955
CTS730_PASS: profile=2 VIC=34 peak_us=16.716734 limit_us=34.837958 CTS_mean_ppm=1.000 ACR_interval_ppm=3.529
```

### `tb_hdmi_cts730_vic16_192k_2s_phase`

Recorded status **MODEL_EQUIVALENT**

```text
CTS730_RESULT PROFILE=3 VIC=16 SLOT_SPREAD=1 PCLK=148500000 H_TOTAL=2200 AUDIO_RATE=192000 N=24576 EXPECTED_CTS=148500 Ts_s=2.099998 n=403200 Fs_actual_Hz=192000.192 accepted_total=403212 accepted_in_Ts=403200 transmitted_in_Ts=403200 transmitted_total=403212 pending=0 ACR_in_Ts=2100 ACR_total=2101 ACR_mean_interval_us=999.995471 ACR_actual_Hz=1000.004529 ACR_expected_Hz=1000.001000 ACR_rate_ppm=3.529 CTS_mean_ppm=1.000 ACR_value_errors=0 AVI=127 AudioInfo=127 underflow=0 input_drop=0 seq_errors=0 frame_marker_errors=0 maxgap_cycles=2200 line_prepares=141750 sample_packets=185845 packet_samples_1=44095 packet_samples_2=66145 packet_samples_3=75605 packet_samples_4=0 secondary_sample_packets=44095 Tmin_us=-10.846791 Tmax_us=3.240738 peak_deviation_us=7.043764 limit_us=20.023143 drain_timeout=955
CTS730_PASS: profile=3 VIC=16 peak_us=7.043764 limit_us=20.023143 CTS_mean_ppm=1.000 ACR_interval_ppm=3.529
```

## Board and certification

- CTS 7-1 requires BOARD_VERIFIED evidence for DDC, reading EDID again after HPD stays low for over 100 ms and real sink interoperability.
- CTS 7-2 through 7-15 require electrical fixtures, instruments and hardware.
- ATC_CERTIFIED requires an authorized test center result for the product and build.
