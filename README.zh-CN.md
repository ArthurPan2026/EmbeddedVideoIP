# EmbeddedVideoIP v3.0.0

[English](README.md) · **简体中文**

**在 AMD 7 系列 FPGA 上连接 AXI4-Stream 视频流水线与 HDMI。** 发送端将像素和立体声 PCM 送往显示器，接收端从外部信号源采集视频和音频。每个实例的方向固定，同时收发需要两个实例和独立的控制地址。

[v3 音频接线、时钟与运行控制](docs/audio-v3.zh-CN.md) · [上一稳定版 v2.1.1](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/tag/v2.1.1)

新架构分开处理采样节拍与 PCM 数据传输。TX 可按本地时钟播放突发数据，也可跟踪外部采样参考。RX 输出恢复的采样节拍。双实例转发前须核对下游音频能力。

| 方向 | 视频与双声道 24 位 PCM | 接线要点 |
|---|---|---|
| TX · 0 | 从上游接收 AXI4-Stream | 50 MHz 参考时钟。上游负责缩放，平台负责 HPD 和 DDC |
| RX · 1 | 向下游输出 AXI4-Stream | 200 MHz 参考和视频流时钟，100 MHz 控制与 PCM 时钟 |

TX 支持[九种逐行模式](contracts/video_modes.json)、8 bpc RGB 和 YCbCr 4:4:4。RX 可将 YCbCr 4:4:4 和 4:2:2 转为 RGB。XC7Z020-1 上存在 PHY 最小周期违例，**1080p60 仅供实验**。

![HDMI 发送和接收数据通路](docs/figures/guide-ports.zh-CN.svg)

## 选型与集成

使用 Vivado 2025.2.1 和同一套 3.0.0 硬件及驱动，核对 `ArthurPanFPGA:video:embedded_video_ip:3.0` 和 coreRevision 1。首次调试 TX 时关闭音频，发送 640 × 480 RGB 彩条，检查每行 640 次握手、每帧 480 个行尾以及持续增长的帧计数。调试 RX 时对比两次状态快照，确认尺寸稳定且丢帧计数无增量。

[集成步骤](docs/integration.zh-CN.md) · [架构与时钟](docs/architecture.zh-CN.md) · [接口](docs/composite-ip-api.zh-CN.md) · [寄存器](docs/register-map.zh-CN.md) · [FPGAFlow](docs/compatibility.zh-CN.md) · [源码构建](docs/build-and-use.zh-CN.md)

## v3.0.0 验证范围

[下载硬件、驱动和中英文手册](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/tag/v3.0.0)。升级时重新生成收发实例并更新驱动。RX 视频使用 200 MHz 的 `rx_axis_clk`，PCM 和采样参考使用 100 MHz 的 `aclk`。

Zybo Z7-20 直连回环通过 70 个稳定窗口，核对 9,064,105 对立体声样本。另一次 VGA 48 kHz 短测核对 434,158 对样本，无新增样本、像素或包错误。板上夹具共用晶振。XC7Z020-1 的 1080p60 仍存在串行器周期违例，仅供实验。详见[验证记录](docs/validation.zh-CN.md)。

## 历史基线资源与验证记录（v2.1.1）

| XC7Z020-1 | LUT | FF | BRAM | DSP | WNS / WHS (ns) |
|---|---:|---:|---:|---:|---:|
| TX | 3568 | 3047 | 1 | 11 | 0.636 / 0.330 |
| RX | 3084 | 4067 | 2.5 | 11 | 1.101 / 0.330 |

表中为两个方向各自的布线结果。集成后需在目标系统中复核时序、跨时钟域路径和 PHY 限制。

### 上一稳定版验证范围

v2.1.1 的 Zybo Z7-20 回环复验覆盖八种模式、56 条有向切换与 30 次复位注入。RGB 修正版夹具核对 49,917 帧。1080p60 未纳入此次板测，HDMI CTS 认证仍待完成。

[验证记录](docs/validation.zh-CN.md) · [逐项矩阵](docs/evip-cts-v2.1-matrix.zh-CN.md) · [复现指南](docs/evip-cts-v2.1.zh-CN.md) · [许可证](LICENSES/README.zh-CN.md)
