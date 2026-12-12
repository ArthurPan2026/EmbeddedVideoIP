# 视频输出架构

![视频通路](figures/video-overview.svg)

## 视频输入与时序

接入工程从帧缓冲或其他源取得视频，完成格式转换与缩放。IP 在 TVALID 和 TREADY 同时有效时接收像素，按 SOF 和 EOL 检查每帧的宽高。帧首锁存输入尺寸，下一次模式提交不会改变上一帧的检查基准。错误标志用于诊断，不裁剪或修复输入。

## 模式和链路

XGUI 决定可用 VIC、音频和 DVI 能力，PS 根据显示设备 EDID 选择交集。源尺寸准备完成后，PS 原子提交模式和链路。相同 VIC 的链路或色彩更新无需重启时钟。断开与无共同模式分别处理，见[兼容性](compatibility.md)。

## 音频和 TMDS

HDMI 路径对 PCM 样本进行跨时钟域缓冲并调度音频、ACR 与 InfoFrame。DVI 路径仅发视频和控制符号。采样率由编译配置确定。发送端使用 7 系列串行化资源。

[时钟域](figures/clock-domains.svg) · [数据包流水线](figures/packet-pipeline.svg) · [暂存边界](figures/packet-staging-boundary.svg)
