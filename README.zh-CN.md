# EmbeddedVideoIP V2.1

[English](README.md) · **简体中文**

面向 AMD 7 系列的 HDMI 收发 IP。每个实例通过 `DIRECTION` 选择一个方向。同时收发需要两个实例。Vivado 2025.2.1 使用 `ArthurPanFPGA:video:embedded_video_ip:2.1`，coreRevision 6。硬件和 Zynq-7000 驱动包版本均为 2.1.0。

| 方向 | 视频与双声道 24 位 PCM | 接线要点 |
|---|---|---|
| TX · 0 | 从上游接收 AXI4-Stream | 50 MHz 参考时钟。上游负责缩放，平台负责 HPD 和 DDC |
| RX · 1 | 向下游输出 AXI4-Stream | 200 MHz 参考时钟，独立流时钟。下游持续接收，播放前按输入采样率适配 |

[九种 VIC](contracts/video_modes.json) 支持逐行视频。TX 支持 8 bpc RGB 和 YCbCr 4:4:4。掩码保留位 0，全选为 511。仅使用 DVI 时先关闭音频，再启用 DVI。首次接入可从 640 × 480 RGB 彩条开始。

![发送与接收数据路径](docs/figures/video-overview.zh-CN.svg)

## 选型与集成

[下载硬件与驱动](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/tag/v2.1.0) · [集成手册](docs/integration.zh-CN.md) · [架构与时钟](docs/architecture.zh-CN.md) · [接口](docs/composite-ip-api.zh-CN.md) · [寄存器](docs/register-map.zh-CN.md) · [FPGAFlow](docs/compatibility.zh-CN.md)

| XC7Z020-1 | LUT | FF | BRAM | DSP | WNS / WHS (ns) |
|---|---:|---:|---:|---:|---:|
| TX | 3568 | 3047 | 1 | 11 | 0.636 / 0.330 |
| RX | 3084 | 4067 | 2.5 | 11 | 1.101 / 0.330 |

表中为独立布线结果。**1080p60 仅供实验**，该器件仍有 PHY 最小周期违例。异步 PCM 需要背压或速率适配。

## 验证范围

Zybo Z7-20 自动回环耗时 258.638 秒，覆盖 72 条有向切换与 45 组 RGB 音视频组合。独立时基测试另计。尚未完成 HDMI CTS 认证。

[验证记录](docs/validation.zh-CN.md) · [逐项矩阵](docs/evip-cts-v2.1-matrix.zh-CN.md) · [复现指南](docs/evip-cts-v2.1.zh-CN.md) · [许可证](LICENSES/README.zh-CN.md)
