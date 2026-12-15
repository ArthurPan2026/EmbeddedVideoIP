# 验证记录与复现方法

[English](validation.md) · **简体中文**

## v1.1.2 的验证范围

[v1.1.2](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/tag/v1.1.2) 修复了切换分辨率时上一帧高度误报的问题。以下记录区分版本定向验证、主分支 CI 和整机测试。单独列出的历史数据供设计评估使用。

| 项目 | 检查内容和实测结果 | 证据 |
|---|---|---|
| PS 和工具 | C 驱动测试通过。50 项 Python 测试通过，覆盖 EDID、HPD 重试、DVI 回退、参数和打包工具 | [主分支 f151fbe 的 CI](https://github.com/ArthurPan2026/EmbeddedVideoIP/actions/runs/48965742461) |
| 可移植 RTL | Icarus Verilog 的 6 个测试台通过 | [CI 命令](../.github/workflows/ci.yml) · [执行脚本](../tools/run_iverilog_tests.py) |
| 帧尺寸切换 | XSim 在旧逻辑下复现完整 480p 帧报错 `0x00000002`。修复后 4 模式、背压和切换用例通过。真实截短帧仍报错 | [测试台](../tests/rtl/tb_embedded_video_ip_axis_core.sv) |
| 形式化 | 2026-12-11 定向运行 3 项通过。AXI 核心 BMC 深度 16，视频时序 BMC 深度 24，模式切换控制器使用 `prove` 模式、深度 20 | [任务定义](../tests/formal/run_evip_formal.py) |
| Vivado 集成 | 硬件 IP 与 Zynq-7000 PS 库已发布。Zybo Z7-20 接入工程完成四档切换 | [发布附件](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/tag/v1.1.2) |
| 电气与互操作 | 未提供眼图、全设备兼容性或 HDMI ATC 证书。使用目标板和目标显示器时需单独验证 | [证据类型与适用范围](hdmi-1.4b-conformance.zh-CN.md) |

BMC 只检查指定深度内的性质。上表中的 3 项不代表整个形式化目录已在 v1.1.2 重跑。CI 也不执行完整 Vivado 实现和 HDMI 长窗测试。

## Zybo Z7-20 实板

2026-12-12，GBA-Zynq7020 使用 EmbeddedVideoIP v1.1.2。下表每档取一次正式模式测试。README 则汇总全部 35 个 10 秒窗口，包含重复验证、游戏和冒烟测试。输入帧率按 IP 接受的 SOF 计算，不能当作 TMDS 线速或显示器刷新率的独立测量。

| 模式 | IP 输入帧率 | 模式切换、游戏加载与返回菜单 |
|---|---:|---|
| 480p60 | 59.80 fps | 通过 |
| 720p60 | 59.90 fps | 通过 |
| 1080p30 | 30.00 fps | 通过 |
| 1080p60 | 59.90 fps | 通过，保留串行器时序例外 |

整机实现编号为 `20261212T065936Z-c4653a6a64`。WNS 为 +0.522 ns，WHS 为 +0.204 ns，TNS、THS 和 DRC 错误均为 0。Bus Skew 通过。CDC-4、CDC-6 和 CDC-15 分别为 8、8 和 2668 项。1080p60 仍有 8 条 OSERDESE2 最小周期违例。正的建立和保持裕量不覆盖这类检查。

[整机验证记录](https://github.com/ArthurPan2026/GBA-Zynq7020/blob/v1.1.0/docs/verification.md) · [逐窗口数据与构建身份](https://github.com/ArthurPan2026/GBA-Zynq7020/blob/v1.1.0/docs/evidence/verification-summary.json)

### 复算首页的统计值

在 GBA-Zynq7020 v1.1.0 源码根目录运行以下脚本。仅按时长筛选，保留所有通过和失败记录。10 个 3 秒 ROM 冷启动窗口不参与统计。单窗帧率的分辨率为 0.1 fps，均值保留 3 位小数便于复算。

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

## 独立综合

2026-12-13，使用 GitHub v1.1.2 硬件 ZIP，SHA-256 为 `6877899b96bbc7350c0aa70c3459ef4e6fb789b4dd65728fc6735889d27a51cc`。Vivado 2025.2.1 Build 6403652，器件为 `xc7z020clg400-1`。配置为 `composite_audio_on`，模式掩码 `0xF`，音频 48 kHz，`COLORIMETRY=0`、`YCC_RANGE=0`。

独立综合使用 3510 个逻辑 LUT、83 个存储 LUT、2923 个寄存器、1 个 RAMB36E1 和 11 个 DSP。时钟和输出资源包括 3 个 MMCME2_ADV、7 个 BUFGCTRL、1 个 BUFIO、1 个 BUFR 和 8 个 OSERDESE2，未用 PLL。各项占比见 [README](../README.zh-CN.md#资源预算)。

| 综合后检查 | 最差裕量 | 总负裕量 | 失败端点 / 总端点 |
|---|---:|---:|---:|
| Setup | +0.353 ns | 0 ns | 0 / 6927 |
| Hold | −0.256 ns | −7.684 ns | 30 / 6868 |
| Pulse Width | −0.320 ns | −2.562 ns | 8 / 3094 |

最小周期报告中，1080p60 的 OSERDESE2 时钟周期为 1.347 ns，要求至少 1.667 ns。独立综合尚未布局布线，不能从这些数据推断整机最终的保持裕量。上文的正 WHS 来自另一份整机布线后报告。

| CDC 规则 | 严重性 | 数量 | 报告分类 |
|---|---|---:|---|
| CDC-3 | Info | 65 | 单比特同步，带 ASYNC_REG |
| CDC-4 | Critical | 8 | 未识别的多比特跨域结构，涉及音频 FIFO 格雷码指针 |
| CDC-6 | Warning | 8 | 多比特同步，带 ASYNC_REG |
| CDC-9 | Info | 8 | 异步复位同步，带 ASYNC_REG |
| CDC-15 | Warning | 192 | 时钟使能控制的跨域路径 |

表中保留 Vivado 的原始分类。接入工程需复查 CDC-4 对应的指针同步、最大延迟和总线偏斜约束。不能只按告警条数判断功能是否正确。

在源码根目录解压发布包，配置好 Vivado 环境后运行以下命令。请使用新的输出目录，脚本会重建该目录内的工程。

```sh
vivado -mode batch -source tools/synth_composite.tcl -tclargs \
  "$PWD" "$PWD/embedded-video-ip/ip_repo" xc7z020clg400-1 \
  "$PWD/build/review-v112-ooc" composite_audio_on \
  ENABLE_720P60=1 ENABLE_1080P30=1 ENABLE_1080P60=1 \
  ENABLE_HDMI_AUDIO=1 DVI_ONLY=0
```

核对 `utilization.rpt`、`timing_summary.rpt` 和 `cdc.rpt`。本次资源报告 SHA-256 为 `dde4fbd00055914e0106c9481b11f8a6035fa21082e805c653007ad5afbed3d7`，时序报告为 `25acdace2c1b980e640238a528c3f7dfa59abcb0430188cc4862e3d21efdfa4f`。报告包含生成日期，重跑时应比较参数和指标。

## 参数和协议测试

| 项目 | 可复核的结果 | 适用范围 |
|---|---|---|
| XGUI 参数 | 2026-12-13 从发布包读取 IP-XACT 选项，Z3 5.5.0 检查的 12 条性质全部通过。8 种模式掩码 × 2 种 DVI-only 设置 × 2 种音频开关 × 5 档采样率 × 2 种色度矩阵 × 2 种范围，共 640 个状态 | 检查掩码、最大尺寸、选项依赖和可达性。没有为 640 个状态分别跑布局布线 |
| HDMI 音频 | [已记录的 9 个长窗](hdmi-1.4b-conformance.zh-CN.md)中，峰值与 CTS 7-30 限值的最大比值为 65.56%。对应 VIC 1、192 kHz、2.1 s，峰值 24.244136 µs，限值 36.981317 µs | 2026-12-05 的数字模型与 RTL 包轨迹。其他 VIC 的 192 kHz 向量为工程压力测试 |
| HDMI 视频及数据包 | 覆盖 TMDS 符号、控制周期、AVI 与 Audio InfoFrame、ACR、BCH 和 DVI 互操作模型 | [CTS 矩阵](cts-1.4b-verification-matrix.zh-CN.md)列出每项适用性和测试台。用例存在不等于本次运行通过 |

## 复现测试

在仓库根目录执行。主机与可移植 RTL 测试需要 GCC、Python 3.15、Icarus Verilog 和 vvp。

```sh
mkdir -p build/fpga-flow/ci
gcc -std=c99 -Wall -Wextra -Werror -pedantic -Isoftware \
  software/video_edid.c software/video_out.c tests/host/test_video_out.c \
  -o build/fpga-flow/ci/test_video_out
build/fpga-flow/ci/test_video_out
python3.15 -m unittest discover -s tests/host
python3.15 tools/run_iverilog_tests.py
```

安装 SymbiYosys 和任务脚本所需的求解器后，可复现定向形式化检查。执行 XGUI 检查时使用上文解压的发布包。

```sh
python3.15 tests/formal/run_evip_formal.py --only embedded_video_ip_axis_core \
  --only hdmi_mode_transition_ctrl --only hdmi_video_timing_gen
python3.15 -m pip install -r tools/requirements-xgui-formal.txt
python3.15 tools/verify_xgui_formal.py \
  --component embedded-video-ip/ip_repo/panfpga/embedded_video_ip/component.xml \
  --output build/fpga-flow/xgui-formal-proof.json
```

实际接入时另存工具版本、器件和速度等级、模式掩码、音频和色彩参数、构建编号及产物 SHA-256。先检查布线后时序、CDC、DRC 和输入带宽，再用目标显示器检查热插拔、切换、画面和声音。
