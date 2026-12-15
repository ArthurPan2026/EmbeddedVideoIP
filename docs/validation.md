# Validation and reproduction

**English** · [简体中文](validation.zh-CN.md)

## v1.1.2 scope

[v1.1.2](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/tag/v1.1.2) fixes a false frame-height error when resolution changes. Release checks, main CI and board measurements have separate scopes.

- [CI at f151fbe](https://github.com/ArthurPan2026/EmbeddedVideoIP/actions/runs/48965742461) passed the C driver and 50 Python tests covering EDID, HPD retry, fallback, parameters and packaging. Six Icarus benches passed. See [workflow](../.github/workflows/ci.yml) and [runner](../tools/run_iverilog_tests.py).
- [XSim](../tests/rtl/tb_embedded_video_ip_axis_core.sv) reproduced 0x00000002 for a complete 480p frame before the fix. Four modes, stalls and transitions passed afterward. Truncated frames still faulted.
- On 2026-12-11 three [formal tasks](../tests/formal/run_evip_formal.py) passed. AXI and timing BMC depths were 16 and 24. Transition prove depth was 20. BMC covers only its bound. This run covered a subset of formal tasks. CI omits full implementation and long HDMI tests.
- [Hardware and PS packages](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/tag/v1.1.2) shipped. Eye diagrams, universal interoperability and ATC certification remain outside the [available evidence](hdmi-1.4b-conformance.md).

## Zybo Z7-20

On 2026-12-12 GBA-Zynq7020 used EVIP v1.1.2. Each row shows one mode test. The README combines 35 separate ten-second windows. SOF measures accepted input, independent of output refresh or wire rate.

| Mode | Input | Switch, load and return |
|---|---:|---|
| 480p60 | 59.80 fps | Passed |
| 720p60 | 59.90 fps | Passed |
| 1080p30 | 30.00 fps | Passed |
| 1080p60 | 59.90 fps | Passed with serializer exception |

Routed system `20261212T065936Z-c4653a6a64` had WNS +0.522 ns, WHS +0.204 ns, zero TNS, THS and DRC errors and passing bus skew. CDC-4, CDC-6 and CDC-15 counts were 8, 8 and 2668. Eight OSERDESE2 minimum-period violations remain at 1080p60 despite positive setup and hold.

[System record](https://github.com/ArthurPan2026/GBA-Zynq7020/blob/v1.1.0/docs/verification.md) · [Raw windows](https://github.com/ArthurPan2026/GBA-Zynq7020/blob/v1.1.0/docs/evidence/verification-summary.json)

Reproduce from GBA-Zynq7020 v1.1.0 root. Filter only by duration, excluding ten three-second cold starts. Resolution is 0.1 fps per window. Means retain three decimal places.

```python
import json
from pathlib import Path
from statistics import mean

rows = json.loads(Path("docs/evidence/verification-summary.json").read_text(
    encoding="utf-8"))["windows"]
for mode in ("480p60", "720p60", "1080p30", "1080p60"):
    group = [r for r in rows if r["mode"] == mode and r["elapsed_ms"] == 10000]
    fps = [r["evip_input_sof_fps"] for r in group]
    print(mode, sum(r["passed"] for r in group), len(group),
          min(fps), max(fps), round(mean(fps), 3),
          sum(r["faults"] for r in group), sum(r["dma_errors"] for r in group))
```

## Standalone synthesis

On 2026-12-13, use the published hardware ZIP SHA-256 `6877899b96bbc7350c0aa70c3459ef4e6fb789b4dd65728fc6735889d27a51cc`, Vivado 2025.2.1 Build 6403652, xc7z020clg400-1, composite_audio_on, mask 0xF, 48 kHz, COLORIMETRY=0 and YCC_RANGE=0.

3510 logic and 83 memory LUTs, 2923 registers, one RAMB36E1, 11 DSPs, three MMCME2_ADV, seven BUFGCTRL, one BUFIO, one BUFR, eight OSERDESE2 and zero PLLs. See [utilization](../README.md#resource-budget).

| Check | Worst slack | Total negative slack | Failing / total |
|---|---:|---:|---:|
| Setup | +0.353 ns | 0 ns | 0 / 6927 |
| Hold | −0.256 ns | −7.684 ns | 30 / 6868 |
| Pulse Width | −0.320 ns | −2.562 ns | 8 / 3094 |

At 1080p60 the serializer period is 1.347 ns against a minimum of 1.667 ns. This is pre-placement. Positive system WHS above comes from a separate routed design.

| Rule | Severity | Count | Class |
|---|---|---:|---|
| CDC-3 | Info | 65 | Single bit with ASYNC_REG |
| CDC-4 | Critical | 8 | Unrecognized multibit crossing on audio FIFO Gray pointers |
| CDC-6 | Warning | 8 | Multibit with ASYNC_REG |
| CDC-9 | Info | 8 | Async reset with ASYNC_REG |
| CDC-15 | Warning | 192 | Clock-enable paths |

Review pointer synchronization, max delay and bus skew in the consumer. Extract the release at repository root. Use a new output directory because the script recreates the project.

```sh
vivado -mode batch -source tools/synth_composite.tcl -tclargs \
  "$PWD" "$PWD/embedded-video-ip/ip_repo" xc7z020clg400-1 \
  "$PWD/build/review-v112-ooc" composite_audio_on \
  ENABLE_720P60=1 ENABLE_1080P30=1 ENABLE_1080P60=1 \
  ENABLE_HDMI_AUDIO=1 DVI_ONLY=0
```

Inspect utilization.rpt, timing_summary.rpt and cdc.rpt. Recorded utilization SHA-256 `dde4fbd00055914e0106c9481b11f8a6035fa21082e805c653007ad5afbed3d7` and timing `25acdace2c1b980e640238a528c3f7dfa59abcb0430188cc4862e3d21efdfa4f` include dates. Compare settings and metrics on rerun.

## Parameters and protocol

On 2026-12-13 Z3 5.5.0 passed 12 IP-XACT properties for 8 masks × 2 DVI settings × 2 audio settings × 5 rates × 2 matrices × 2 ranges. This checks masks, sizes, dependencies and reachability across 640 configurations without implementing each one.

[Audio tests](hdmi-1.4b-conformance.md) on 2026-12-05 reached 65.56% at VIC 1, 192 kHz over 2.1 s, 24.244136 µs against 36.981317 µs. Other 192 kHz modes are stress cases. See the [CTS matrix](cts-1.4b-verification-matrix.md) for TMDS, control, InfoFrames, ACR, BCH and DVI models.

## Reproduce

Use GCC, Python 3.15, Icarus Verilog and vvp at repository root.

```sh
mkdir -p build/fpga-flow/ci
gcc -std=c99 -Wall -Wextra -Werror -pedantic -Isoftware \
  software/video_edid.c software/video_out.c tests/host/test_video_out.c \
  -o build/fpga-flow/ci/test_video_out
build/fpga-flow/ci/test_video_out
python3.15 -m unittest discover -s tests/host
python3.15 tools/run_iverilog_tests.py
```

Install SymbiYosys and required solvers. Use the extracted package for XGUI checks.

```sh
python3.15 tests/formal/run_evip_formal.py --only embedded_video_ip_axis_core \
  --only hdmi_mode_transition_ctrl --only hdmi_video_timing_gen
python3.15 -m pip install -r tools/requirements-xgui-formal.txt
python3.15 tools/verify_xgui_formal.py \
  --component embedded-video-ip/ip_repo/panfpga/embedded_video_ip/component.xml \
  --output build/fpga-flow/xgui-formal-proof.json
```

Archive tool versions, part and speed grade, mask, color, audio, run ID and SHA-256. Review routed timing, CDC, DRC and throughput, then test hot-plug, transitions, picture and sound.
