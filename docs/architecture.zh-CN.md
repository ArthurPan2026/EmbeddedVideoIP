# EmbeddedVideoIP V2.1 收发架构

[English](architecture.md) · **简体中文**

[产品手册](product-guide.zh-CN.md)采用适合打印的 [HDMI 接口简图](figures/guide-ports.zh-CN.svg)，展示两种可选数据通路。[可编辑图源](figures/guide-ports.zh-CN.drawio)随文提供。下文各图进一步标出控制与时钟连接。

![单个实例选择发送或接收。缩放由上游完成。](figures/video-overview.zh-CN.svg)

*图 1. 单个实例选择发送或接收。缩放由上游完成。* [Draw.io 图源](figures/video-overview.zh-CN.drawio)

## RX 接收路径

TMDS 输入经采样、通道对齐和符号解码后，视频与 PCM 分别进入异步 FIFO。接收逻辑检查包头和子包的 BCH，解析 AVI、音频信息帧与 ACR。视频 FIFO 深 2048 拍，PCM FIFO 深 512 拍。视频用 rx_axis_clk，PCM 和采样参考用 aclk。状态快照跨入控制域。详见[集成手册](integration.zh-CN.md)。

## TX 视频输入与时序

接入工程从帧缓冲或其他源取得视频，完成格式转换与缩放。IP 在 TVALID 和 TREADY 同时有效时接收像素，按 SOF 和 EOL 检查每帧的宽高。帧首锁存输入尺寸，下一次模式提交不会改变上一帧的检查基准。错误标志用于诊断，不裁剪或修复输入。

## 模式和链路

XGUI 决定可用 VIC、音频和 DVI 能力，PS 根据显示设备 EDID 选择交集。源尺寸准备完成后，PS 原子提交模式和链路。相同 VIC 的链路或色彩更新无需重启时钟。断开与无共同模式分别处理，见[兼容性](compatibility.zh-CN.md)。

## 音频和 TMDS

TX 的 PLL 从 50 MHz 输入生成各模式的参考时钟。MMCM 提供一路 5 倍频 DDR 时钟和两路像素频率时钟。RX 的 CLKOUT1 并行驱动直通模式的 BUFR 和全局 BUFG。200 MHz 的 rx_ref_clk 用于校准 IDELAYE2。视频输出使用独立的 rx_axis_clk，测试平台将其设为 200 MHz。

HDMI 路径对 PCM 样本进行跨时钟域缓冲并调度音频、ACR 与 InfoFrame。DVI 路径仅发视频和控制符号。采样率由编译配置确定。发送端使用 7 系列串行化资源。

XC7Z020-1 在 1080p60 下有 8 条串行器最小周期违例。

![串行时钟为像素时钟的五倍，1080p60 下分别为 742.5 和 148.5 MHz。](figures/clock-domains.zh-CN.svg)

*图 2. 串行时钟为像素时钟的五倍，1080p60 下分别为 742.5 和 148.5 MHz。* [Draw.io 图源](figures/clock-domains.zh-CN.drawio)

![调度器让视频和数据岛分时使用三条 TMDS 数据通道。](figures/packet-pipeline.zh-CN.svg)

*图 3. 调度器让视频和数据岛分时使用三条 TMDS 数据通道。* [Draw.io 图源](figures/packet-pipeline.zh-CN.drawio)

![满足发送条件的包按 ACR、AVI、音频信息帧、样本的顺序仲裁。关闭音频后仅 AVI 可保持待发。](figures/packet-staging-boundary.zh-CN.svg)

*图 4. 满足发送条件的包按 ACR、AVI、音频信息帧、样本的顺序仲裁。关闭音频后仅 AVI 可保持待发。* [Draw.io 图源](figures/packet-staging-boundary.zh-CN.drawio)

## 历史缩放器设计

自 1.1.0 起，接入工程负责缩放。图 5 至图 8 记录旧版实现，供维护时查阅。新设计请参考 [VPSS 接入](vpss-integration.zh-CN.md)。

![两组行缓存支持预取，精确 1:1 走旁路。](figures/scaler-prefetch.zh-CN.svg)

*图 5. 两组行缓存支持预取，精确 1:1 走旁路。* [Draw.io 图源](figures/scaler-prefetch.zh-CN.drawio)

![输出越过行标签后，输入可以复用该组缓存。](figures/scaler-bank-ownership.zh-CN.svg)

*图 6. 输出越过行标签后，输入可以复用该组缓存。* [Draw.io 图源](figures/scaler-bank-ownership.zh-CN.drawio)

![读请求与输出握手分别推进不同的计数器。](figures/scaler-axis-handshake.zh-CN.svg)

*图 7. 读请求与输出握手分别推进不同的计数器。* [Draw.io 图源](figures/scaler-axis-handshake.zh-CN.drawio)

![活动窗口控制读取，背压时冻结输出坐标。](figures/scaler-timing-path.zh-CN.svg)

*图 8. 活动窗口控制读取，背压时冻结输出坐标。* [Draw.io 图源](figures/scaler-timing-path.zh-CN.drawio)
