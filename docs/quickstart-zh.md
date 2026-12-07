# EmbeddedVideoIP 1.1.0 快速开始

## 准备 IP 包

从 GitHub Releases 下载 EmbeddedVideoIP 1.1.0 的硬件 IP ZIP 与 Zynq-7000 PS 库 ZIP，并用 SHA256SUMS 校验。解压后将硬件 IP 包中的 ip_repo 添加到 Vivado IP Repository。

Vivado IP 标识为 panfpga.org:video:embedded_video_ip:2.0。1.0.4 的 XCI 不支持自动升级，需要删除旧实例并重新添加、重新连接。

## 连接消费工程

1. 将消费端视频源转换为 AMD AXI4-Stream Video：每拍一个 24-bit 像素，TUSER[0] 是 SOF，TLAST 是 EOL，遵循 TREADY 背压。
2. 输入分量顺序遵循 AMD UG934 RBG：TDATA[23:16] 为 R，TDATA[15:8] 为 B，TDATA[7:0] 为 G。
3. 如果输入源与目标显示模式尺寸不同，在消费工程的 Block Design 中增加 VPSS Scaler Only，并在 EVIP 前输出目标尺寸的视频流。消费工程配置和复位 VPSS；EVIP 不实现缩放。
4. 连接 S_AXI、aclk、aresetn、hdmi_ref_clk 和 TMDS。只有编译 HDMI PCM 音频时才连接 S_AXIS_AUDIO_PCM 与 audio_pcm_clk。
5. 在 XGUI 勾选需要的输出模式。640x480p60/VIC 1 总是启用；最大输入宽高由其余勾选模式自动推导。

## PS 初始化顺序

1. 消费端平台适配器读取 HPD 与 EDID。
2. 调用 VideoOut_GetBuildCapabilities 读取实例化的 XGUI 模式掩码、DVI-only 和音频能力，再调用 VideoOut_SelectEdidMode 选择 EDID 与已编译模式的交集。
3. 先把源或 VPSS 配置成选定 VIC 的尺寸和 24-bit RBG AXI Video 输出。
4. 调用 VideoOut_ConfigureMode，传入 selection、build capabilities 和实际输入宽高。
5. 轮询 VideoOut_GetStatus，确认配置就绪且模式切换不再 busy。

有效 DVI EDID 不含 HDMI VSDB 时会作为正常 DVI sink处理。HPD 低时不输出 480p 回退画面；DDC/EDID 在 HPD 高下连续三次读取或校验失败后，PS 策略返回 640x480p60 DVI-safe fallback，应用需先把源/VPSS 改成 640x480 再提交。详细寄存器定义见[寄存器图](register-map.md)。
