# EmbeddedVideoIP 1.1.2

EmbeddedVideoIP 是面向 AMD 7 系列器件的单路视频显示输出核心。它接收一条规范化的 24 位 AMD AXI4-Stream Video 视频流，提供 480p60、720p60、1080p30 和 1080p60 输出时序，并支持 DVI/HDMI TMDS 链路。产品版本为 1.1.2，Vivado VLNV 为 `panfpga.org:video:embedded_video_ip:2.0`。

此版本与 1.0.4 的接口不兼容。视频源转换、源选择、缩放几何以及格式/stride 配置均由消费项目负责。旧版 1.0.4 XCI 必须重新实例化并重新连接；Git 历史和 1.0.4 示例仍保留。

Vivado IP 定制窗口右上方的 **Documentation** 链接会打开 [EmbeddedVideoIP 的 GitHub 主页](https://github.com/ArthurPan2026/EmbeddedVideoIP)。

## 职责划分

| EmbeddedVideoIP | 消费项目 |
|---|---|
| 接收 24 位 AXI Video、RBG 像素位序、SOF/EOL 和 TREADY 背压 | 把源存储器或 AXI 流转换为规定的视频输入流 |
| 检查实际输入行和帧的尺寸 | 配置视频源并保持输入尺寸符合当前输出模式 |
| 产生输出时序并完成 DVI/HDMI TMDS 发送 | 使用平台硬件读取 HPD、DDC 和 EDID |
| 通过 PS API 选择已编入的输出模式 | 按需在 EVIP 前配置 VPSS Scaler Only |
| 可选 HDMI PCM 数据包和运行时 RGB/YCbCr 选择 | 协调 VPSS 复位、源尺寸和模式切换 |

## 视频输入契约

每个已接受的 AXI4-Stream beat 表示一个像素。`TUSER[0]` 表示帧开始（SOF），`TLAST` 表示行结束（EOL），`TREADY` 提供背压。`TDATA` 遵循 AMD UG934 RBG 位序：`[23:16]` 为 R、`[15:8]` 为 B、`[7:0]` 为 G。

输入宽高必须与当前选择的输出模式完全相同。XGUI 始终启用 640×480p60/VIC 1；1280×720p60/VIC 4、1920×1080p30/VIC 34 和 1920×1080p60/VIC 16 可按项目需要选择。XGUI 显示的最大输入尺寸由编译时启用的最大模式推导。

需要缩放时，消费项目可在 EVIP 上游使用 AMD Video Processing Subsystem 的 Scaler Only 模式，并按 PG231 配置和复位该 IP。EVIP 本身不包含 VPSS 或视频源转换逻辑。

## HDMI 与 DVI

DVI-only 是可选的编译能力。勾选后固定使用 RGB/DVI framing，并在综合时移除 HDMI 数据包和音频路径；输出模式能力列表保持不变。勾选 DVI-only 时，`Include HDMI Audio` 变为灰色且不可编辑，采样率、Colorimetry 和 YCbCr Range 控件也会禁用；其勾选值保留，取消 DVI-only 后恢复可编辑。未勾选时的新实例默认包含 HDMI 音频能力，采样率为 48 kHz；PS 根据 EDID 选择 DVI 或 HDMI 链路，也可在运行时选择 RGB 或 YCbCr 4:4:4。DVI 安全启动和故障回退使用 RGB。

当 HDMI 音频路径未编入时，XGUI/Block Design 会隐藏 `S_AXIS_AUDIO_PCM` 和 `audio_pcm_clk`；视频流、AXI-Lite、TMDS 和必要时钟仍保留。有效 EDID 未声明 HDMI VSDB 时，PS 策略将其视为正常 DVI 接收端。HPD 拉低后会停用视频流并等待接收端连接。DDC/EDID 连续三次读取失败后，返回 640×480p60 DVI-safe 回退请求；提交该模式前，消费项目应先将视频源或 VPSS 重新配置到 VGA。有效接收端若没有与编译能力的共同模式，则返回 `NO_COMMON_MODE`。

## 安装与构建

1. 从 GitHub Releases 下载对应的 1.1.2 硬件 IP ZIP 和 PS 库 ZIP，并用 `SHA256SUMS` 校验。
2. 将硬件包中的 `ip_repo` 目录加入 Vivado，并实例化 `panfpga.org:video:embedded_video_ip:2.0`。
3. 连接 `S_AXIS_VIDEO`、`S_AXI`、时钟/复位和 TMDS。只有 HDMI 音频能力已编入时才连接 `S_AXIS_AUDIO_PCM`。
4. 消费端应用先读取 EDID、配置视频源/VPSS 输出尺寸，再调用配套 1.1.2 PS 库中的 `VideoOut_ConfigureMode`。

可直接打开的 1.1.x 示例工程由 `examples/vivado/zybo_z7_20/create_gui_project.tcl` 生成。已提交的 GUI_1_0_4 工程仅作为历史 1.0.4 示例。

源码开发请使用仓库中的 FPGAFlow 工程：

    fpga-flow --project fpga-project.toml plan
    fpga-flow --project fpga-project.toml release

Package 阶段会生成并验证当前 IP Catalog 条目；Release 阶段会生成硬件包、PS 库包及对应哈希。更多信息见[构建与使用](docs/build-and-use.md)、[Composite API](docs/composite-ip-api.md)、[寄存器映射](docs/register-map.md)和[兼容性/迁移](docs/compatibility.md)。

## 验证范围

Release 回归覆盖 PS 端 EDID/模式策略、24 位 AXI Video 直通与背压、四种输出时序、DVI/HDMI 数据包行为、XGUI 能力推导、IP Catalog 实例化和全模式综合报告。VPSS 的资源占用和时序属于消费系统，必须在消费项目中单独验证。

## 许可证

RTL/硬件接口：CERN-OHL-W-2.0。PS 库：Apache-2.0。文档：CC-BY-4.0。详情见 `LICENSES`。
