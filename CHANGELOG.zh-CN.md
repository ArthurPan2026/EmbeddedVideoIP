# 更新日志

[English](CHANGELOG.md) · **简体中文**

## 3.0.0

收发两端需重新生成并同步更换驱动。音频接口将 PCM 传输和实际采样事件分开。发送端支持七档立体声 LPCM、自动识别参考、VGA 分数时钟比及参考丢失处理。接收端提供参考有效标志，音频改用 100 MHz 控制时钟。详见[音频手册](docs/audio-v3.zh-CN.md)及[验证记录](docs/validation.zh-CN.md)。

## 2.1.1

TX 预计算行时隙和帧尺寸匹配结果，寄存光栅时序参数。复合 TX 参考设计的 AXI 时钟提高至 150 MHz。RX 简化 EDID 银行访问和训练逻辑，并修复参考时钟停止期间可能漏掉校准复位的问题。复位期间须保持 RX 的 100 MHz 控制时钟运行。

请使用同版驱动和 coreRevision 7 重新生成实例。VLNV 保持为 `ArthurPanFPGA:video:embedded_video_ip:2.1`。受 PHY 最小周期限制，XC7Z020-1 上的 1080p60 仍为实验模式。

[验证记录](docs/validation.zh-CN.md)

## 2.1.0

新增 RX 接收方向和 Zynq-7000 驱动。每个实例独立选择方向。TX 增至九种逐行时序，修正标清数据岛、长消隐计数和 PCM 调度。请用 coreRevision 6 重新实例化。详见[集成手册](docs/integration.zh-CN.md)和[验证记录](docs/validation.zh-CN.md)。

## 2.0.0

Vivado 标识改为 `ArthurPanFPGA:video:embedded_video_ip:2.0`，TMDS 接口也使用新厂商标识。请替换旧实例并核对接口绑定。输入仍为单路 24 位 R、B、G 排列的视频流，缩放由上游完成。新增集成清单和 Vivado XSim 检查。XC7Z020-1 上的 1080p60 仍限实验使用。

## 1.1.2

- 在 AXI4-Stream 视频帧首锁存输入尺寸，修复分辨率切换时上一帧被误判为高度错误的问题。

## 1.1.1

- 调整三段数据岛的起始相位，提前两个 TPIXEL，修复 CTS 7-17 控制周期不足，保留 CTS 7-30 音频抖动余量。
- 修复 DVI 启动色彩和全范围 RGB 量化，明确 RGB 与 YCbCr 的 AVI 色度标识。
- 增加 64 组稳态矩阵、动态切换、失锁恢复、音频异步压力、协议监视及带哈希的报告生成。补充形式化验证和 PS 端 EDID 处理，移除过时的源选择及缩放逻辑。

## 1.1.0

- Vivado VLNV 升级到 2.0。原多源缩放接口改为单路 24 位 RBG AXI Video。1.0.4 实例需重新连接。
- 源选择、格式转换、步长和缩放几何配置移到接入工程。始终支持 VIC 1，其余三个模式按需编入。
- 新增 DVI-only、EDID 能力交集、模式原子提交、断开处理和有界回退，更新接口与寄存器说明。

## 1.0.0

- 引入音频相位累加与数据包暂存，增加长窗口 CTS 7-30 模型和四模式数字验证。
- 扩展 InfoFrame、ACR、LPCM、BCH、量化、YCbCr 及数据包时序测试。更新 Zynq-7000 库和 EDID 模式选择。该版本 coreRevision 为 32。

## 早期开发记录

2026 年 11 月至 12 月初完成工程流程迁移、模式复位修复、双行 BRAM 缩放及定向发布验证。dev.18 和 dev.28 的 IP Catalog、采集与资源记录对应旧接口。当前的缩放职责见[兼容性说明](docs/compatibility.zh-CN.md)。
