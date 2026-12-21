# EmbeddedVideoIP V2.1.1

[English](README.md) · **简体中文**

**在 AMD 7 系列 FPGA 上连接 AXI4-Stream 视频流水线与 HDMI。** 发送端将像素和立体声 PCM 送往显示器，接收端从外部信号源采集视频和音频。每个实例的方向固定，同时收发需要两个实例和独立的控制地址。

[产品手册](docs/product-guide.zh-CN.md) · [硬件与 Zynq-7000 驱动](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/tag/v2.1.1) · [首次接入](docs/ip-package-quickstart.zh-CN.md) · [验证记录](docs/validation.zh-CN.md)

TX 预计算行时隙和帧尺寸匹配结果，寄存光栅时序参数。复合 TX 参考设计的 AXI 时钟提高至 150 MHz。RX 简化 EDID 银行访问和训练逻辑，并修复参考时钟停止期间可能漏掉校准复位的问题。复位期间须保持 RX 的 100 MHz 控制时钟运行。

| 方向 | 视频与双声道 24 位 PCM | 接线要点 |
|---|---|---|
| TX · 0 | 从上游接收 AXI4-Stream | 50 MHz 参考时钟。上游负责缩放，平台负责 HPD 和 DDC |
| RX · 1 | 向下游输出 AXI4-Stream | 200 MHz 参考时钟，独立流时钟。下游持续接收，播放前按输入采样率适配 |

TX 支持[九种逐行模式](contracts/video_modes.json)、8 bpc RGB 和 YCbCr 4:4:4。RX 可将 YCbCr 4:4:4 和 4:2:2 转为 RGB。XC7Z020-1 上存在 PHY 最小周期违例，**1080p60 仅供实验**。

![HDMI 发送和接收数据通路](docs/figures/guide-ports.zh-CN.svg)

## 选型与集成

使用 Vivado 2025.2.1 和同一套 2.1.1 硬件及驱动，核对 `ArthurPanFPGA:video:embedded_video_ip:2.1` 和 coreRevision 7。首次调试 TX 时关闭音频，发送 640 × 480 RGB 彩条，检查每行 640 次握手、每帧 480 个行尾以及持续增长的帧计数。调试 RX 时对比两次状态快照，确认尺寸稳定且丢帧计数无增量。

[集成步骤](docs/integration.zh-CN.md) · [架构与时钟](docs/architecture.zh-CN.md) · [接口](docs/composite-ip-api.zh-CN.md) · [寄存器](docs/register-map.zh-CN.md) · [FPGAFlow](docs/compatibility.zh-CN.md) · [源码构建](docs/build-and-use.zh-CN.md)

## 资源与时序

| XC7Z020-1 | LUT | FF | BRAM | DSP | WNS / WHS (ns) |
|---|---:|---:|---:|---:|---:|
| TX | 3568 | 3047 | 1 | 11 | 0.636 / 0.330 |
| RX | 3084 | 4067 | 2.5 | 11 | 1.101 / 0.330 |

表中为两个方向各自的布线结果。集成后需在目标系统中复核时序、跨时钟域路径和 PHY 限制。

## 验证范围

v2.1.1 的 Zybo Z7-20 回环复验覆盖八种模式、56 条有向切换与 30 次复位注入。RGB 修正版夹具核对 49,917 帧。1080p60 未纳入此次板测，HDMI CTS 认证仍待完成。

[验证记录](docs/validation.zh-CN.md) · [逐项矩阵](docs/evip-cts-v2.1-matrix.zh-CN.md) · [复现指南](docs/evip-cts-v2.1.zh-CN.md) · [许可证](LICENSES/README.zh-CN.md)
