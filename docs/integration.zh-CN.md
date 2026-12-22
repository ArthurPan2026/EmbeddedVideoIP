# EmbeddedVideoIP V3.0.0 集成手册

[English](integration.md) · **简体中文**

## 1　确定方向和时钟

每实例固定一个方向。需要同时收发时，分别分配 AXI4-Lite 地址。视频回送还需要处理输入输出速率差。接收端没有帧缓存，不能保证任意时长的背压。

| 项目 | TX · DIRECTION=0 | RX · DIRECTION=1 |
|---|---|---|
| 视频 | s_axis_video 输入 | m_axis_video 输出 |
| 立体声 PCM | s_axis_audio_pcm 输入 | m_axis_audio_pcm 输出 |
| 参考时钟 | hdmi_ref_clk，50 MHz | rx_ref_clk，200 MHz |
| 数据时钟 | 视频用 aclk，音频用 audio_pcm_clk | 视频用 rx_axis_clk，PCM 和采样参考用 aclk |
| DDC 与 HPD | 平台负责读取和响应 | 内部双缓冲 EDID 与 HPD |

RX 控制时钟 aclk 用 100 MHz。流时钟须为视频峰值和背压留余量，主回环采用 200 MHz。RX 和音频监视口都是源。连接独立 DAC 前须提供缓冲和速率匹配。

## 2　安装和接线

仅当本地目录已收录 3.0.0 时使用下列命令，否则请从 Release 手动安装。在空的应用工程中使用 FPGAFlow 2.0.1 执行以下命令。安装 RX 时，在第一条命令末尾添加 `--set EmbeddedVideoIP.DIRECTION=1`。参数选择与诊断步骤详见[产品手册](product-guide.zh-CN.md)。

```sh
fpga-flow ip add EmbeddedVideoIP@3.0.0
fpga-flow ip validate
fpga-flow ip sync --offline
fpga-flow ip generate
```

在空白 Block Design 中加载 `.fpga-flow-ip/integrate.tcl`。按同目录的 `drivers.json` 加入源码和头文件。平台完成引脚、时钟、低有效复位和地址分配。手动安装及 Vitis 示例见[快速接入](ip-package-quickstart.zh-CN.md)。

## 3　首帧与首个音频样本

1. **TX** 首先关闭音频，以 VIC 1 输出 640 × 480 RGB 彩条。输入按 R、B、G 从高到低排列。只送有效像素，首像素置 TUSER，行尾置 TLAST。每帧应有 480 个行尾，每行 640 次握手。
2. 从 SUPPORTED_VICS 与显示设备 EDID 取交集。掩码位序为 VIC 1、4、34、16、2、3、17、18、19。先准备上游尺寸，再同时提交链路和模式。DVI 只用 RGB，配置时先关闭音频。
3. **RX** 确认 ID 为 `0x45560210`。等待 LINK 掩码 `0xE3` 全部置位且 INFO 位 2 为 1。调用 `evip_rx_read`，连续读取两次，确认尺寸不变、帧数增加且丢帧和包错误计数不增长。
4. 接通 48 kHz 双声道 PCM。每拍一对 24 位样本。检查 N、CTS 和 PCM 握手。采样率估算为 TMDS 时钟频率乘 N 再除以 128 × CTS。CTS 为零时不能据此计算新频率。

## 4　运行诊断

| 现象 | 先检查 | 处理 |
|---|---|---|
| RX 黑屏 | LINK 位 0、1、7:5 与 HPD 位 2 | 分别查锁定、延迟校准、三通道对齐和 EDID |
| 有帧但颜色异常 | AVI、RBG 字节序、量化范围 | 先用纯红、绿、蓝定位，再检查色彩矩阵 |
| 画面断续 | DROPS 低 16 位和 BAD_FRAMES 增量 | 持续拉高 TREADY，复核接收吞吐和输入时序 |
| 音频断续 | DROPS 高 16 位和实际采样率 | 区分 PCM 溢出与长期频偏，检查背压或速率转换 |
| EDID 更新失败 | LINK 位 3 忙、位 4 拒绝 | 用 `evip_rx_set_edid` 提交两块共 256 字节，逐块验和并等待 HPD 恢复 |

寄存器按方向解释。详见[寄存器表](register-map.zh-CN.md)、[时钟架构](architecture.zh-CN.md)和[验证边界](validation.zh-CN.md)。
