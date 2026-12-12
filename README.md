# EmbeddedVideoIP

EmbeddedVideoIP 是面向 AMD 7 系列器件的视频输出 IP。它接收一路 24 位 AXI4-Stream Video，支持 480p60、720p60、1080p30 和 1080p60 的 HDMI 或 DVI 输出。接入工程负责视频源选择、格式转换和缩放。

## 版本状态

当前产品版本为 [1.1.2](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/tag/v1.1.2)，Vivado IP 标识为 `panfpga.org:video:embedded_video_ip:2.0`。从旧版接口迁移时，请先阅读[兼容性说明](docs/compatibility.md)。

## 系统架构

![视频输入、时序和输出通路](docs/figures/video-overview.svg)

## 主要功能与接入分工

| EmbeddedVideoIP | 接入工程 |
|---|---|
| 接收 24 位 AXI Video、RBG 像素位序、SOF/EOL 和 TREADY 背压 | 把源存储器或 AXI 流转换为规定的视频输入流 |
| 检查实际输入行和帧的尺寸 | 配置视频源并保持输入尺寸符合当前输出模式 |
| 产生输出时序并完成 DVI/HDMI TMDS 发送 | 使用平台硬件读取 HPD、DDC 和 EDID |
| 通过 PS API 选择已编入的输出模式 | 按需在 EVIP 前配置 VPSS Scaler Only |
| 可选 HDMI PCM 数据包和运行时 RGB/YCbCr 选择 | 协调 VPSS 复位、源尺寸和模式切换 |

## 快速开始

1. 从 GitHub Releases 下载对应的 1.1.2 硬件 IP ZIP 和 PS 库 ZIP，并用 `SHA256SUMS` 校验。
2. 将硬件包中的 `ip_repo` 目录加入 Vivado，并实例化 `panfpga.org:video:embedded_video_ip:2.0`。
3. 连接 `S_AXIS_VIDEO`、`S_AXI`、时钟/复位和 TMDS。只有 HDMI 音频能力已编入时才连接 `S_AXIS_AUDIO_PCM`。
4. 消费端应用先读取 EDID、配置视频源/VPSS 输出尺寸，再调用配套 1.1.2 PS 库中的 `VideoOut_ConfigureMode`。

可直接打开的 1.1.x 示例工程由 `examples/vivado/zybo_z7_20/create_gui_project.tcl` 生成。已提交的 GUI_1_0_4 工程仅作为历史 1.0.4 示例。


## 验证范围

工程提供 PS 主机测试、数字仿真、XGUI 检查和 Vivado 集成验证。外部缩放器、整机时序、显示设备互操作性及电气合规须单独验证。

## 文档导航

- 开始使用 · [构建和使用](docs/build-and-use.md) · [发布包接入](docs/ip-package-quickstart.md)
- 系统设计 · [架构](docs/architecture.md) · [兼容性](docs/compatibility.md) · [VPSS 集成](docs/vpss-integration.md)
- 接口参考 · [组合 IP 接口](docs/composite-ip-api.md) · [寄存器](docs/register-map.md)
- 验证与标准 · [HDMI 规范说明](docs/hdmi-1.4b-conformance.md) · [CTS 矩阵](docs/cts-1.4b-verification-matrix.md) · [验证记录](docs/validation.md)
- [更新日志](CHANGELOG.md)

## 许可证

RTL/硬件接口：CERN-OHL-W-2.0。PS 库：Apache-2.0。文档：CC-BY-4.0。详情见 `LICENSES`。
