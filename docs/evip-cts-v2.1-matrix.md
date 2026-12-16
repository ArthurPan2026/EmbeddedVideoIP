# HDMI 1.4b CTS · EmbeddedVideoIP V2.1

**English** · [简体中文](evip-cts-v2.1-matrix.zh-CN.md)

Simulation and board subsets are separate. No certification is claimed. Conditional exclusions depend on the current outputs and EDID.
## Automated board checks passed. CTS remains incomplete.

Board wall time 258.638 s. Coverage includes 72 transitions, 45 RGB audio/video combinations, 9 YCbCr 4:4:4 modes, 12 SD color cases and 4 stress vectors. Offline mutation tests rejected 259 cases.

Builds, full RTL regression, offline review and independent model audits are separate. Timed loopback shares one on-board crystal; a separate PS (33.3333 MHz) vs PL (125 MHz) dual-crystal hardware run verified +72.141 ppm offset at 48003.52 Hz across all 9 resolutions with zero errors. External 1 ppm instruments, listening and display checks remain outstanding. Known PHY minimum-period exceptions remain.

## Standalone and loopback implementation

TX and RX are separate builds. Only routed results gate acceptance. Power is a Vivado estimate with confidence level. Exceptions count reviewed PHY minimum-period paths.

|Role|Stage|LUT|FF|BRAM|DSP|WNS (ns)|WHS (ns)|PHY|W / confidence|
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
|tx|synth|3559|3025|1|11|-0.031|-0.305|8|—|
|tx|placed|3567|3045|1|11|0.663|0.122|8|—|
|tx|routed|3568|3047|1|11|0.636|0.330|8|0.503 / Medium|
|rx|synth|3174|4321|2.5|11|0.599|0.008|13|—|
|rx|placed|3084|4067|2.5|11|1.268|-1.165|13|—|
|rx|routed|3084|4067|2.5|11|1.101|0.330|13|0.277 / Low|
|board|routed|5857|7795|2.5|13|0.618|0.351|21|0.775 / Medium|
|audio-32000|routed|5853|7787|2.5|13|0.538|0.350|21|0.776 / Medium|
|audio-44100|routed|5879|7816|2.5|13|0.581|0.350|21|0.778 / Medium|
|audio-96000|routed|5884|7811|2.5|13|0.921|0.350|21|0.777 / Medium|
|audio-192000|routed|5862|7810|2.5|13|0.733|0.351|21|0.781 / Medium|
|ycc444|routed|6091|8109|2.5|22|0.998|0.351|21|0.781 / Medium|
|sd|routed|4122|6741|2.5|11|0.861|0.308|13|0.639 / Low|
|colors|routed|3611|6161|3|11|0.723|0.350|13|0.635 / Medium|
|dense|routed|3549|6206|2.5|11|0.667|0.350|13|0.645 / Medium|
|stress|routed|4591|6488|4|11|0.742|0.351|13|0.638 / Medium|

## Loopback and audio windows

|Mode|Frames|PCM pairs|Packets|
|---|---:|---:|---:|
|480p5994_43|541|432909|331449|
|480p5994_169|543|434762|332866|
|576p50_43|451|433296|328129|
|576p50_169|452|434576|329101|
|720p50|650|624090|637578|
|vga|542|434300|358719|
|720p60|543|433842|443966|
|1080p30|271|434229|362128|
|1080p60|1501|1200786|1228805|

|Vector|Peak (µs)|Limit (µs)|Peak / limit|
|---|---:|---:|---:|
|tb_hdmi_cts730_vic1_32k_2s_phase|16.180899|63.034008|25.67%|
|tb_hdmi_cts730_vic1_44k1_2s_phase|25.768713|54.459639|47.32%|
|tb_hdmi_cts730_vic1_48k_2s_phase|16.180422|52.617509|30.75%|
|tb_hdmi_cts730_vic1_96k_2s_phase|21.008872|42.200959|49.78%|
|tb_hdmi_cts730_vic1_192k_2s_phase|21.794625|36.992748|58.92%|
|tb_hdmi_cts730_vic1_10s_48k_phase|16.180209|52.617509|30.75%|
|tb_hdmi_cts730_vic4_192k_2s_phase|11.133827|27.430550|40.59%|
|tb_hdmi_cts730_vic34_192k_2s_phase|16.716734|34.837958|47.98%|
|tb_hdmi_cts730_vic16_192k_2s_phase|7.043764|20.023143|35.18%|
|tb_evip_sd_48000|26.712964|52.611112|50.77%|
|tb_evip_sd_32000|16.296297|63.027779|25.86%|
|tb_evip_sd_44100|27.634165|54.453515|50.75%|
|tb_evip_sd_192000|20.317130|36.986111|54.93%|

## Evidence by ID


|ID|PDF / print|Test|Status|Evidence or condition|
|---|---|---|---|---|
|7-1|105 / 96|EDID-Related Behavior|PARTIAL|sd.log, driver.log, host.log|
|7-2|108 / 99|TMDS –VL|EXCLUDED_ELECTRICAL||
|7-3|113 / 104|TMDS – VOFF|EXCLUDED_ELECTRICAL||
|7-4|115 / 106|TMDS – TRISE, TFALL|EXCLUDED_ELECTRICAL||
|7-5|119 / 110|Reserved|RESERVED||
|7-6|119 / 110|TMDS – Inter-Pair Skew|EXCLUDED_ELECTRICAL||
|7-7|123 / 114|TMDS – Intra-Pair Skew|EXCLUDED_ELECTRICAL||
|7-8|127 / 118|TMDS – Clock Duty Cycle|EXCLUDED_ELECTRICAL||
|7-9|131 / 122|TMDS – Clock Jitter|EXCLUDED_ELECTRICAL||
|7-10|135 / 126|TMDS – Data Eye Diagram|EXCLUDED_ELECTRICAL||
|7-11|140 / 131|+5V Power|EXCLUDED_ELECTRICAL||
|7-12|141 / 132|Hot Plug Detect|EXCLUDED_ELECTRICAL||
|7-13|143 / 134|DDC/CEC Capacitance and Voltage|EXCLUDED_ELECTRICAL||
|7-14|147 / 138|CEC Line Connectivity|EXCLUDED_ELECTRICAL||
|7-15|150 / 141|CEC Line Degradation|EXCLUDED_ELECTRICAL||
|7-16|155 / 146|Legal Codes|SIM_ONLY|tb_hdmi_primitives, tb_hdmi_video_encoder, tb_hdmi_7series_output_serdes, tb_hdmi_source_protocol_monitor, tb_cts_protocol_full_compliance|
|7-17|156 / 147|Basic Protocol|SIM_ONLY|tb_cts_dynamic_transitions_stress, tb_hdmi_packet_assembler, tb_hdmi_line_slot_scheduler, tb_hdmi_tmds_mode_mux, tb_hdmi_source_protocol_monitor, tb_hdmi_14b_cts_scoreboard, tb_cts_protocol_full_compliance|
|7-18|158 / 149|Extended Control Period|SIM_ONLY|tb_hdmi_source_protocol_monitor|
|7-19|159 / 150|Packet Types|SIM_ONLY|tb_hdmi_packet_assembler, tb_hdmi_audio_packets, tb_hdmi_color_avi_infoframe, tb_hdmi_source_protocol_monitor, tb_cts_protocol_full_compliance|
|7-20|163 / 154|Reserved|RESERVED||
|7-21|163 / 154|Minimum Format Support|SIM_ONLY|tb_hdmi_video_timing_gen, tb_cts_protocol_full_compliance|
|7-22|164 / 155|Additional Format Support|NOT_APPLICABLE|No secondary analog or uncompressed digital video output is claimed. Reclassify as in-scope if such an output is added.|
|7-23|165 / 156|Pixel Encoding – RGB to RGB-only Sink|SIM_ONLY|tb_hdmi_color_avi_infoframe, tb_hdmi_rgb_quantization, tb_cts_protocol_full_compliance|
|7-24|167 / 158|Pixel Encoding – YCBCR to YCBCR Sink|SIM_ONLY|tb_hdmi_color_avi_infoframe, tb_cts_protocol_full_compliance|
|7-25|169 / 160|Video Format Timing|SIM_ONLY|tb_hdmi_video_timing_gen, tb_hdmi_four_mode_clocks, tb_cts_protocol_full_compliance|
|7-26|173 / 164|Pixel Repetition|SIM_ONLY|tb_hdmi_color_avi_infoframe|
|7-27|176 / 167|AVI InfoFrame|SIM_ONLY|tb_hdmi_color_avi_infoframe, tb_hdmi_packet_assembler, tb_hdmi_rgb_quantization, tb_cts_protocol_full_compliance|
|7-28|180 / 171|IEC 60958/IEC 61937|SIM_ONLY|tb_cts_audio_async_drift_and_underflow, tb_hdmi_audio_packets, tb_hdmi_pcm_packet_source, tb_hdmi_pcm_profile_rates, tb_cts_protocol_full_compliance|
|7-29|182 / 173|ACR|SIM_ONLY|tb_hdmi_cts730_vic1_32k_2s_phase, tb_hdmi_cts730_vic1_44k1_2s_phase, tb_hdmi_cts730_vic1_10s_48k_phase, tb_evip_sd_32000, tb_evip_sd_44100, tb_evip_sd_48000|
|7-30|183 / 174|Audio Sample Packet Jitter|SIM_ONLY|tb_hdmi_cts730_vic1_192k_2s_phase, tb_hdmi_cts730_vic1_10s_48k_phase, tb_evip_sd_48000, tb_evip_sd_192000|
|7-31|186 / 177|Audio InfoFrame|SIM_ONLY|tb_hdmi_audio_packets, tb_hdmi_pcm_packet_source|
|7-32|188 / 179|Audio Sample Packet Layout|SIM_ONLY|tb_cts_audio_async_drift_and_underflow, tb_hdmi_audio_packets, tb_hdmi_pcm_packet_source, tb_cts_protocol_full_compliance|
|7-33|192 / 183|Interoperability With DVI|SIM_ONLY|tb_cts_dynamic_transitions_stress, tb_hdmi_tmds_mode_mux, tb_hdmi_mode_transition_ctrl, tb_hdmi_source_protocol_monitor, tb_cts_protocol_full_compliance|
|7-34|194 / 185|Deep Color|NOT_APPLICABLE|No deep color is claimed.|
|7-35|196 / 187|Gamut Metadata Transmission|NOT_APPLICABLE|No xvYCC or extended colorimetry is claimed.|
|7-36|197 / 188|High-Bitrate Audio|NOT_APPLICABLE|Only LPCM is claimed; HBR audio is not supported.|
|7-37|198 / 189|One Bit Audio|NOT_APPLICABLE|One-Bit audio is not supported.|
|7-38|201 / 192|3D Video Format Timing|NOT_APPLICABLE|No 3D video is claimed.|
|7-39|213 / 204|4K x 2K Video Format Timing|NOT_APPLICABLE|No 4K x 2K video is claimed.|
|7-40|217 / 208|Extended Colorimetry Transmission (without xvYCC)|NOT_APPLICABLE|No extended colorimetry is claimed; this remains a separate conditional test from 7-35.|
|8-1|220 / 211|EDID Readable|BOARD_ONLY|sd.log|
|8-2|221 / 212|EDID VESA Structure|BOARD_ONLY|edid.log, protocol.log, edid.bin|
|8-3|223 / 214|CEA Timing Extension Structure|BOARD_ONLY|edid.log, protocol.log, edid.bin|
|8-4|232 / 223|TMDS – Termination Voltage|EXCLUDED_ELECTRICAL||
|8-5|234 / 225|TMDS – Min/Max Differential Swing Tolerance|EXCLUDED_ELECTRICAL||
|8-6|237 / 228|TMDS – Intra-Pair Skew|EXCLUDED_ELECTRICAL||
|8-7|241 / 232|TMDS – Jitter Tolerance|EXCLUDED_ELECTRICAL||
|8-8|253 / 244|TMDS – Differential Impedance|EXCLUDED_ELECTRICAL||
|8-9|256 / 247|DDC/CEC Line Capacitance and Voltage|EXCLUDED_ELECTRICAL||
|8-10|259 / 250|HPD Output Voltage|EXCLUDED_ELECTRICAL||
|8-11|260 / 251|HPD Output Resistance|EXCLUDED_ELECTRICAL||
|8-12|262 / 253|+5V Power Max Current|EXCLUDED_ELECTRICAL||
|8-13|264 / 255|CEC Line Connectivity|EXCLUDED_ELECTRICAL||
|8-14|267 / 258|CEC Line Degradation|EXCLUDED_ELECTRICAL||
|8-15|270 / 261|Character Synchronization|PARTIAL|dense.log, dense_wave.log|
|8-16|271 / 262|Acceptance of All Valid Packet Types|PARTIAL|stress.log, limits.log|
|8-17|273 / 264|Basic Format Support Requirements|BOARD_ONLY|edid.log, protocol.log, edid.bin|
|8-18|275 / 266|HDMI Format Support Requirements|BOARD_ONLY|edid.log, protocol.log, edid.bin|
|8-19|277 / 268|Pixel Encoding Requirements|BOARD_ONLY|colors.log|
|8-20|278 / 269|Video Format Timing|MODEL_EQUIVALENT|frequency.json + raster.log (18 digital points)|
|8-21|281 / 272|Audio Clock Regeneration|PARTIAL|stress.log, limits.log|
|8-22|282 / 273|Audio Sample Packet Jitter|PARTIAL|stress.log, limits.log|
|8-23|283 / 274|Audio Formats|PARTIAL|audio-*.log + board.log|
|8-24|285 / 276|Interoperability With DVI|PARTIAL|sd.log|
|8-25|286 / 277|Deep Color|NOT_APPLICABLE|Deep Color absent from the tested EDID profile|
|8-26|287 / 278|Reserved|RESERVED||
|8-27|288 / 279|High Bitrate Audio|NOT_APPLICABLE|HBR absent from the tested EDID profile|
|8-28|289 / 280|One Bit Audio|NOT_APPLICABLE|One Bit Audio absent from the tested EDID profile|
|8-29|289 / 280|3D Video Format Timing|NOT_APPLICABLE|3D absent from the tested EDID profile|
|8-30|293 / 284|4K x 2K Video Format Timing|NOT_APPLICABLE|4K absent from the tested EDID profile|
|8-31|295 / 286|AVI InfoFrame supporting Extended Colorimetry, Content Type and Selectable YCC Quantization Range|NOT_APPLICABLE|Extended colorimetry, content type and selectable YCC quantization per EDID absent from the tested EDID profile|

## Inputs, criteria and gaps

|ID|Stimulus|Expected|Outstanding|
|---|---|---|---|
|7-1|Pulse HPD low >100 ms with 2 and 4 blocks including extension map, HDMI VSDB >=6 bytes|Read 0+1 and 0+2 respectively at <=100 kHz|DDC emulator, 750 pF and I2C capture. Cable ROM has a five-byte VSDB. Four-block reads are host tests only.|
|7-16|Capture video, control, guards and TERC4|All 10-bit codes legal|Independent encoding analyzer|
|7-17|Switch HDMI and DVI, decode control, guard and island boundaries|Valid preambles, control intervals, packet alignment and no spurious encryption enable|External CTL capture through transitions|
|7-18|Scan each 50 ms interval|At least one control period >=32 characters|External capture, additional formats beyond long RTL windows|
|7-19|Exercise HDMI basic audio EDID and packet cases|Legal types, cadence, header, ECC and payload|Analyzer EDID permutations and packet capture|
|7-21|Compare declared formats to VIC 1, 2, 3, 17, 18|At least one declared|Product CDF sign-off|
|7-23|Present RGB-only EDID per timing|Correct RGB picture, range and AVI|EDID emulator and picture analyzer|
|7-24|Enable both YCbCr flags per timing|Picture and AVI match encoding and colorimetry|EDID emulator and picture analyzer|
|7-25|Measure nine timings at 24 bpp|Active, total and sync polarities match VIC|Calibrated timing analyzer|
|7-26|Compare pixel repetition with measured timing and AVI|No repetition on these VICs|Timing analyzer|
|7-27|Use known aspect content and decode AVI|Check cadence, checksum, VIC, aspect, color and quantization|Analyzer with selectable EDID and known content|
|7-28|480p stereo LPCM 32/44.1/48 kHz|IEC block, sample flags, channel status and parity valid|Independent audio stream capture|
|7-29|480p stereo 32/44.1/48 kHz >=2 s, N in [128Fs/1500,128Fs/300]|Mean CTS per clock accuracy class, mean interval within 2000 ppm of N/(128Fs)|1 ppm TMDS measurement and external ACR capture|
|7-30|VIC 1 192 kHz and VIC 2 48 kHz >=2 s. Also VIC 2 192 kHz|Half residual span <= line + sample period, project requires <2/3 of limit|Independent packet timestamps and measured Fs|
|7-31|480p stereo PCM, inspect 0x84|At least once per two fields, header 01/0A, checksum and payload valid|External Audio InfoFrame capture|
|7-32|Stereo PCM, decode layout and sample presence|Legal SP and B sequence, layout 0|External sample capture|
|7-33|No VSDB, HDMI VSDB length 5 and >5|DVI has no guards or islands, HDMI restores both|Controlled EDID switching and analyzer|
|8-1|Read complete EDID with +5 V applied and verify power states|All blocks readable without unexpected NACK|Independent reader and product power states|
|8-2|Parse captured base block and DTD|Header, version, digital input, ranges, preferred timing and checksums consistent|Complete VESA descriptor review|
|8-3|Inspect CTA v3 extension and data block bounds|SVD, SAD, HDMI VSDB and speaker allocation agree with capabilities|External EDID analysis and CDF comparison|
|8-15|No clock to VGA, 12/13 control characters, 730 islands/frame|Lock and decode 2920 packets/frame without data errors|Observe initial acquisition and actual displayed image|
|8-16|480p48k, Null/GCP/VSIF/AVI/SPD/Audio/MPEG in blanking|No interruption, correct video and PCM|Independent generator and output observation|
|8-17|Compare preferred DTD with SVD list and image dimensions|1920x1080p60 16:9 matches VIC 16, all advertised formats present|Product capability declaration|
|8-18|Inspect 50 and 60 Hz HDTV format sets|SVD includes 2 or 3, 4 or 5, 17 or 18 and 19 or 20|Product capability declaration|
|8-19|Check paired YCC bits and SD RGB/422/444 ramps|Pixel, line, frame and AVI compare without errors|Display inspection with external generator|
|8-20|Apply low and high pixel clocks per EDID format|Stable lock, correct color, placement, aspect, no visible jitter|Calibrated independent source and display. 30 Hz endpoints derived.|
|8-21|480p 48 kHz stereo 1 kHz, N/CTS 4096/18000 and 20480/90000|Continuous audio with correct regenerated rate|Physical clock recovery, playback and listening|
|8-22|480p 48 kHz stereo N/CTS 6144/27000, peak jitter 52.6111 us|No artifacts, silence or dropouts|Physical playback and listening|
|8-23|Check stereo PCM 32/44.1/48 kHz plus advertised 96/192 kHz|Receive each rate continuously|Playback and SAD depth coverage beyond 24-bit loop|
|8-24|480p RGB without guards or data islands, supplemental 576p and recovery|Uninterrupted DVI picture and no audio packets|External DVI source and display|

## Failed or unverified simulations

These comparisons disable phase scheduling used by the release TX. All 13 production windows were independently recalculated.

- tb_hdmi_cts730_vic1_192k_2s  [2100474186000] %Fatal: tb_hdmi_cts730_measure.sv:361: Assertion failed in tb_hdmi_cts730_vic1_192k_2s.test: CTS 7-30 failure: abs(Tmax-Tmin)/2 44.901653 us must be <= T_H-line + T_audio-sample 36.994596 us
- tb_hdmi_cts730_vic1_192k_2s_fixed  [2100540893000] %Fatal: tb_hdmi_cts730_measure.sv:319: Assertion failed in tb_hdmi_cts730_vic1_192k_2s_fixed.test: insufficient transmitted samples for 192000 Hz over 2.100 s: 267183
- tb_hdmi_cts730_vic1_192k_2s_spread  [2100474186000] %Fatal: tb_hdmi_cts730_measure.sv:361: Assertion failed in tb_hdmi_cts730_vic1_192k_2s_spread.test: CTS 7-30 failure: abs(Tmax-Tmin)/2 44.901653 us must be <= T_H-line + T_audio-sample 36.994596 us
