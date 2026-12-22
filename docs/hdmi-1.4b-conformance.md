# HDMI 1.4b source conformance

**English** · [简体中文](hdmi-1.4b-conformance.zh-CN.md)

The [project contract](../contracts/hdmi_source_cts.json) defines scope and evidence requirements. Listed benches identify candidate evidence. A product declaration must reflect the actual build, VIC and sink EDID.

## Capabilities and AVI

VIC 1 is mandatory. VIC 4, 34 and 16 are optional. HDMI supports 8-bit RGB or YCbCr 4:4:4 and stereo 24-bit LPCM at 32, 44.1, 48, 96 or 192 kHz. DVI-only removes packet and audio capabilities. DVI-safe startup and DVI framing require RGB. The project makes no claims for Deep Color, xvYCC, extended spaces, HBR, One-Bit Audio, 3D, 4K or a second analog or uncompressed output.

| VIC | Timing | RGB color space | Default RGB range |
|---|---|---|---|
| 1 | 640×480p VESA/VGA | sRGB | Full |
| 4 | 720p60 | BT.709 | Limited |
| 34 | 1080p30 | BT.709 | Limited |
| 16 | 1080p60 | BT.709 | Limited |

Use AVI C=00 for RGB. For YCbCr, signal the actual XGUI matrix per sections 6.7.1 and 8.2.1. C=01 selects BT.601 and C=10 selects BT.709 with EC=000. AVI Q tracks actual range. Check VCDB QS before changing RGB range and require QY for full-range YCbCr. Default to limited YCbCr.

## Scope and release checks

- 7-1 host tests cover malformed EDID, DVI sinks, fallback and reconnect. Board evidence requires DDC transactions, EDID reread after HPD low for over 100 ms and sink testing. Electrical 7-2 through 7-15 require laboratory fixtures regardless of CEC.
- Review 7-16 through 7-19 and 7-21 through 7-33 for declared features. 7-20 is reserved. 7-22 needs an additional video output, absent here. Skip undeclared 7-34 through 7-40 individually. Gamut metadata and extended colorimetry remain distinct.
- For 7-28, `tb_hdmi_audio_packets` checks IEC 60958 current and original rates for all five rates and one B flag per 192 stereo frames.
- Release suites include audio-v3-xsim, audio-v3-formal, default, hdmi-source-digital-cts, audio-cts-long, edid-system-integration, audio-tone, host-tools, manifest-validation and iec60958. Default covers AXI pass-through, dimensions, clock and mode, packets and host tests. Removed 1.0.x scaling lies outside release scope. Fast plans select by path, verify contract or manifest changes and reuse exact bench fingerprints. The short audio matrix has four VICs × seven rates. Tone and long tests run separately.
- For 7-29 the project measures VIC 2 (720×480p) at 32, 44.1 and 48 kHz. For 7-30 it selects VIC 1 at 192 kHz and VIC 2 at 48 kHz. The second measurement shares the 48 kHz trace with 7-29. All four windows last 2.1 seconds. The exact model checks every trace against the current dependency hashes.
- Use audio-v3-xsim for the six managed audio cases and audio-smoke for the static 28-combination matrix and packet tests. Run audio-cts-vga for additional VGA rates, audio-cts-soak for VGA endurance, audio-cts-hd for HD timing changes and audio-cts-async for asynchronous source diagnostics. These are explicit stress suites.

## Evidence levels

MODEL_EQUIVALENT describes RTL or model results. BOARD_VERIFIED binds a measurement to hardware and build. TV_INTEROP_VERIFIED binds a sink and EDID. ATC_CERTIFIED requires formal HDMI Authorized Test Center results for the exact product and build.

`tb_hdmi_source_protocol_monitor` decodes TMDS for four RGB HDMI modes and VIC 1 DVI, checks pixels, DE, HSYNC, VSYNC, two-frame InfoFrame cadence and ordinary control periods of at least 12 TPIXEL. Parallel checks cover extended control lengths and 50 ms cadence.

`tb_cts_protocol_full_compliance` covers 64 steady combinations. `tb_cts_dynamic_transitions_stress` covers mode changes, DVI transitions and lock timeout. `tb_cts_audio_async_drift_and_underflow` covers ±500 and +1000 ppm drift, starvation and full stalls. The [CTS matrix](cts-1.4b-verification-matrix.md) records model evidence from hashed bench.json and run.log files.

After the regression, generate a separate review copy. The default path overwrites the published English snapshot.

```sh
python3 tools/generate_cts_verification_matrix.py --output build/cts-matrix-review.md
```

## CTS 7-30 scheduling

The limit is one horizontal period plus one actual audio sample period. Peak deviation is half the interval spread. The CTS comparison is inclusive. The internal two-thirds limit is strict.

```math
J_{\mathrm{CTS}} = T_H + T_{S,\mathrm{actual}}, \qquad
J_{\mathrm{measured}} = \frac{T_{\max}-T_{\min}}{2}.
```

```math
J_{\mathrm{measured}} < \frac{2}{3}J_{\mathrm{CTS}}.
```

Add the sample rate each pixel clock. Subtract q times the pixel rate only on an irreversible island commit.

```math
E_{k+1}=E_k+F_s-I_k q_k F_{pix},
```

```math
E = mF_s-NF_{pix}.
```

Here I is one only at commit. After m ticks and N samples, E/F_pix is the fractional sample error. Use thresholds for floor(E/F_pix), bound an eligible packet to one through four samples and retain residual error. The three-slot scheduler reserves opportunities for ACR, AVI, audio metadata and ECP. Dequeue on `packet_island_committed` to avoid duplicate or lost samples during cancellation.

Use `tools/cts730_model.py` on CSV traces with integer picoseconds and rational periods. `tools/validate_cts730_model.py` compares the same XSim log and strict threshold. Check sample counts, B flags, underflow and drops. `tools/run_cts730_flow_suite.py` can reuse passed benches only with matching log and trace hashes.

## Recorded Flow and XSim results

`audio-cts-long` run `20261205T150653Z-e6f5da59b2` and `audio_cts_model_crosscheck` run `20261205T150659Z-7ba421c7a4`. Margin equals two-thirds of the limit minus peak.

| Mode and rate | Window | Peak (µs) | Limit (µs) | Ratio | Margin (µs) |
|---|---:|---:|---:|---:|---:|
| VIC 1 / 32 kHz | 2.1 s | 14.092195 | 63.022804 | 22.36% | 27.923008 |
| VIC 1 / 44.1 kHz | 2.1 s | 27.188452 | 54.448364 | 49.93% | 9.110457 |
| VIC 1 / 48 kHz | 2.1 s | 16.194090 | 52.606219 | 30.78% | 18.876723 |
| VIC 1 / 96 kHz | 2.1 s | 20.974873 | 42.189583 | 49.72% | 7.151516 |
| VIC 1 / 192 kHz | 2.1 s | 24.244136 | 36.981317 | 65.56% | 0.410075 |
| VIC 1 / 48 kHz | 10.1 s | 26.494037 | 52.606262 | 50.36% | 8.576805 |
| VIC 4 / 192 kHz | 2.1 s | 11.133827 | 27.430550 | 40.59% | 7.153206 |
| VIC 34 / 192 kHz | 2.1 s | 16.716734 | 34.837958 | 47.98% | 6.508571 |
| VIC 16 / 192 kHz | 2.1 s | 7.043764 | 20.023143 | 35.18% | 6.304998 |

All nine passed both criteria. VIC 1 at 192 kHz was closest at 65.56% with 0.410075 µs remaining. These digital measurements leave electrical compliance, end-to-end latency, interoperability, listening quality and certification open.
