# EmbeddedVideoIP

[English](README.md) · **简体中文**

AMD 7 系列的 **AXI4-Stream Video → HDMI / DVI 发送 IP**。单路输入，1 pixel/clock，RGB888，最高 1920 × 1080p60。内置视频时序、色彩转换、HDMI 音频封包和 TMDS 串行器。通过 AXI4-Lite 控制，附 Zynq-7000 C 驱动。

| 选型条件 | v2.0.0 |
|---|---|
| 器件与工具 | Vivado 2025.2.1，Zybo Z7-20（XC7Z020-1）有实板记录。需要 50 MHz 参考时钟和 4 对 TMDS 差分输出 |
| 接入位置 | 接在视频源或缩放器之后。上游负责从帧缓冲读数和缩放。HPD 和 DDC 由平台提供 |
| 格式边界 | 4 档逐行时序，8 bpc，HDMI RGB / YCbCr 4:4:4 或 DVI RGB。音频限双声道 24 位 LPCM，不支持 4K 和 Deep Color |
| 实板限制 | 480p60、720p60、1080p30 和 1080p60 均已出图。**1080p60 有 8 条 OSERDESE2 最小周期违例**，该档仅作实验使用 |

[下载 v2.0.0](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/tag/v2.0.0) · [快速接入](#快速接入) · [验证结果](#验证结果) · [接口与文档](#接口与文档)

![从上游视频源到 EmbeddedVideoIP 和显示器的信号通路](docs/figures/video-overview.zh-CN.svg)

[架构与 Draw.io 图源](docs/architecture.zh-CN.md)

**源码与正式包**　[v2.0.0](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/tag/v2.0.0) 使用 `ArthurPanFPGA:video:embedded_video_ip:2.0`。v1.1.2 及更早版本使用旧厂商标识，迁移时请重新实例化并检查连线。可直接使用 Vivado，也可选用 [FPGAFlow](https://github.com/ArthurPan2026/FPGAFlow) 的官方目录。

```sh
fpga-flow ip add EmbeddedVideoIP@2.0.0
fpga-flow ip validate
fpga-flow ip generate
```

## 功能与可配置项

| 能力 | 支持范围 |
|---|---|
| 视频输入 | 单路 AXI4-Stream Video，RGB 每分量 8 位，每拍 1 像素，按 **R、B、G** 从高到低排列。支持背压、帧首和行尾检查 |
| 视频输出 | HDMI 或 DVI，IP 生成视频时序、TMDS 编码及差分串行输出。可裁剪为 DVI-only |
| 色彩 | HDMI 支持运行时切换 RGB 与 YCbCr 4:4:4。构建时选 BT.601 或 BT.709 及 YCbCr 范围。IP 负责转换、量化与 AVI InfoFrame。DVI 仅输出全范围 RGB |
| HDMI 音频 | 双声道 24 位 LPCM。构建时选 32、44.1、48、96 或 192 kHz。支持异步 FIFO、音频时钟再生、静音和增益调节 |
| 显示器适配 | PS 库解析 EDID，选择显示器与硬件共同支持的模式，处理热插拔、读取重试和 DVI 回退 |
| 运行时控制 | AXI4-Lite 一次提交尺寸、模式、链路和色彩。同一 VIC 下切换链路或色彩无需重启时钟 |
| 诊断 | 读取当前模式、时钟状态、输入帧数、行宽和帧高错误、音频 FIFO 欠载或溢出及 PHY 错误 |

### 时钟和输入带宽

| 输出模式 | VIC | 像素时钟 | 每通道 TMDS 速率 | 有效像素吞吐量 | RGB888 净带宽 |
|---|---:|---:|---:|---:|---:|
| 640 × 480p60 | 1 | ≈25.179 MHz | ≈251.79 Mbit/s | ≈18.432 Mpixel/s | ≈55.296 MB/s |
| 1280 × 720p60 | 4 | 74.25 MHz | 742.5 Mbit/s | 55.296 Mpixel/s | 165.888 MB/s |
| 1920 × 1080p30 | 34 | 74.25 MHz | 742.5 Mbit/s | 62.208 Mpixel/s | 186.624 MB/s |
| 1920 × 1080p60 | 16 | 148.5 MHz | 1485 Mbit/s | 124.416 Mpixel/s | 373.248 MB/s |

VIC 1 始终启用。其余三档分别由 `ENABLE_720P60`、`ENABLE_1080P30`、`ENABLE_1080P60` 控制，共 8 种组合。表中每条 TMDS 数据通道按每像素 10 bit 计算。RGB888 按每像素 3 字节计算，1 MB = 10⁶ 字节。

吞吐量按有效宽度 × 高度 × 标称帧率估算，不含消隐。`aclk` 每周期最多接收 1 个像素。以 1080p60 为例，即使没有背压，100 MHz 输入也供不上 124.416 Mpixel/s。选时钟时还要为上游停顿和背压留余量。

**输入尺寸必须等于输出有效尺寸。** 例如，将 640 × 480 的图像送到 720p60 显示器时，上游先放大到 1280 × 720。帧缓冲读取、视频源选择和缩放由接入工程负责。需要缩放时可参考 [VPSS 接法](docs/vpss-integration.zh-CN.md)。

### 资源预算

v1.1.2 发布包，Vivado 2025.2.1，`xc7z020clg400-1`。四档全开，HDMI 和 DVI 均可用，双声道 48 kHz 音频。下表为独立综合（OOC）结果，不含上游视频源、帧缓冲或缩放器。

| 资源 | IP 用量 / 器件总量 | 占比 | 资源 | IP 用量 / 器件总量 | 占比 |
|---|---:|---:|---|---:|---:|
| LUT | 3593 / 53,200 | 6.75% | MMCM | 3 / 4 | **75.00%** |
| 寄存器 | 2923 / 106,400 | 2.75% | BUFGCTRL | 7 / 32 | 21.88% |
| BRAM Tile | 1 / 140 | 0.71% | BUFIO | 1 / 16 | 6.25% |
| DSP | 11 / 220 | 5.00% | BUFR | 1 / 16 | 6.25% |

另用 8 个 OSERDESE2。此配置只剩 1 个 MMCM，建议先核对系统时钟规划。综合后 WNS 为 +0.353 ns，WHS 为 −0.256 ns，CDC-4 有 8 项 Critical。布线后需重新检查保持时间和跨时钟域路径。[时序、CDC 与复现命令](docs/validation.zh-CN.md#独立综合)

## 快速接入

首次调试建议用 640 × 480 彩条、RGB 和 DVI 视频。这样可以先验证像素顺序、时序和接线，再启用 EDID 自动选模和 HDMI 音频。

### 1. 下载同一版本的两个包

| 下载 | 用途 |
|---|---|
| [Vivado 硬件 IP](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/download/v2.0.0/EmbeddedVideoIP-2.0.0-vivado-2025.2.1.zip) | 在 Vivado 2025.2.1 中添加 `embedded-video-ip/ip_repo` |
| [Zynq-7000 PS 库](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/download/v2.0.0/EmbeddedVideoIP-PS-Zynq7000-2.0.0.zip) | 在 Vitis 中加入 `Video/Lib` 的源码和头文件 |
| [SHA256SUMS](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/download/v2.0.0/SHA256SUMS) | 在同一目录执行 `sha256sum -c SHA256SUMS` |

在 Vivado 的 IP Repository 中添加上述目录。在 Block Design 中搜索 EmbeddedVideoIP，核对 `ArthurPanFPGA:video:embedded_video_ip:2.0` 和 `coreRevision 5`。从 1.0.4 升级需[重新实例化](docs/compatibility.zh-CN.md)。

### 2. 连接硬件

| 接口 | 首次接入要点 |
|---|---|
| `S_AXIS_VIDEO` | `TDATA[23:16]=R`、`[15:8]=B`、`[7:0]=G`。首像素置 `TUSER[0]`，每行最后一个像素置 `TLAST`。仅在 `TVALID && TREADY` 时推进 |
| `S_AXI` | 接 PS 的 AXI-Lite 主接口并分配基地址。视频和控制共用 `aclk` 与低有效复位 `aresetn` |
| `hdmi_ref_clk`、TMDS | 提供 50 MHz 参考时钟。按板卡原理图约束三对数据和一对时钟 |
| `S_AXIS_AUDIO_PCM` | 发布包默认启用 48 kHz 音频，首次可关闭。启用后接 `audio_pcm_clk`，每次传输左、右声道各 24 位 |
| HPD、DDC | 接到平台的 GPIO 和 I²C 控制器，由应用读取显示器状态和 EDID |

已有源码和解压后的硬件包时，可在仓库根目录运行以下命令查看 Zybo Z7-20 的 Block Design。示例启用四档模式和 48 kHz 音频，会生成工程和封装文件，视频源与板级约束仍需自行提供。

```sh
vivado -mode gui -source examples/vivado/zybo_z7_20/create_gui_project.tcl \
  -tclargs "$PWD/embedded-video-ip/ip_repo"
```

### 3. 启动视频并确认出图

1. 用 `VideoOutXilinx_Bind` 绑定基地址，读取 `VideoOut_GetBuildCapabilities`。确认模式掩码的最低位为 1。
2. 让上游准备好 640 × 480 的完整帧。调用 `VideoOut_ForceDviSafe`，等待模式切换完成，再调用 `VideoOut_Start`。
3. 用 `VideoOut_GetStatus` 检查 `config_ready=1`、`mode_busy=0` 和 `mode_error=0`。连续读取两次，确认 `frame_count` 增长、`frame_error_flags=0`，并检查显示器上的彩条颜色。
4. 接入热插拔后，用 `VideoOut_UpdateConnection` 获取建议模式。先改上游尺寸，再调用 `VideoOut_ConfigureMode`。只有显示器和 IP 同时支持时才启用 HDMI 音频。

[查看 C 示例、接线细节和故障排查](docs/ip-package-quickstart.zh-CN.md)

## 验证结果

### 四档实板数据

Zybo Z7-20 外部集成测试，筛选全部 10 秒窗口，共 35 个，累计 350 秒。各窗口分开采样。帧率取 IP 接受的帧首标志（SOF）计数。

| 模式 | 窗口通过数 | 输入帧率范围（fps） | 均值（fps） | 系统故障 / DMA 错误 |
|---|---:|---:|---:|---:|
| 480p60 | 4 / 4 | 59.80～60.00 | 59.925 | 0 / 0 |
| 720p60 | 4 / 4 | 59.90～60.00 | 59.975 | 0 / 0 |
| 1080p30 | 4 / 4 | 30.00～30.00 | 30.000 | 0 / 0 |
| 1080p60 | 23 / 23 | 59.90～60.00 | 59.996 | 0 / 0 |

输入 SOF 反映视频流进入 IP 的速率。显示器的实际刷新率需在输出端另测。

### 驱动、RTL 和协议

| 测试 | 已确认的结果 | 证据 |
|---|---|---|
| PS 驱动及工具 | C 主机测试、50 项 Python 测试通过 | [GitHub CI](https://github.com/ArthurPan2026/EmbeddedVideoIP/actions/runs/48965742461) |
| RTL 仿真 | 6 个 XSim 测试台通过。另用 XSim 复现并验证了 480p 切至 720p 时的帧高误报修复 | [测试记录](docs/validation.zh-CN.md) |
| 形式化验证 | v1.1.2 定向检查通过，覆盖 AXI 控制、模式切换和视频时序 | [验证范围与深度](docs/validation.zh-CN.md) |
| Vivado 参数 | 640 种 XGUI 参数组合、12 条性质通过 Z3 检查，覆盖 8 种模式掩码 | [配置验证](docs/validation.zh-CN.md) |
| HDMI 数字协议 | 2026-12-05 的 9 个音频长窗中，最大峰值为 CTS 7-30 限值的 65.56%。TMDS、数据岛、InfoFrame 和 ACR 的覆盖范围见矩阵 | [测量数据](docs/hdmi-1.4b-conformance.zh-CN.md) · [CTS 逐项矩阵](docs/cts-1.4b-verification-matrix.zh-CN.md) |

移植时请重新检查目标器件、输入吞吐量和布线后时序。数字仿真和实板出图均不能证明 HDMI 电气合规或 ATC 认证。

## 接口与文档

| 要做的事 | 入口 |
|---|---|
| 集成发布包或从源码构建 | [发布包接入](docs/ip-package-quickstart.zh-CN.md) · [构建和使用](docs/build-and-use.zh-CN.md) · [版本迁移](docs/compatibility.zh-CN.md) |
| 设计视频通路 | [架构与时钟域](docs/architecture.zh-CN.md) · [VPSS 缩放](docs/vpss-integration.zh-CN.md) |
| 编写驱动 | [端口与模式](docs/composite-ip-api.zh-CN.md) · [寄存器](docs/register-map.zh-CN.md) · [C API](software/video_out.h) |
| 复查测试与版本 | [验证记录](docs/validation.zh-CN.md) · [更新日志](CHANGELOG.zh-CN.md) · [正式版本](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases) |

[许可证](LICENSES/README.zh-CN.md)覆盖 RTL 和硬件接口（CERN-OHL-W-2.0）、PS 库（Apache-2.0）及文档（CC-BY-4.0）。
