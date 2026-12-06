# HDMI 1.4b 源端符合性

能力清单位于 [contracts/hdmi_source_cts.json](../contracts/hdmi_source_cts.json)。清单记录本项目的 HDMI 声明、CTS 适用范围和证据要求。清单中的测试台名称是证据入口，不代表测试已经通过。

## 声明配置

支持的时序为 VIC 1（640×480p）、VIC 4（720p60）、VIC 34（1080p30）和 VIC 16（1080p60）。视频格式包括 8-bit RGB 4:4:4。EVIP 的参数化 YCbCr 配置另行支持 8-bit YCbCr 4:4:4。

音频格式为双声道 24-bit LPCM，采样率为 32、44.1、48、96 和 192 kHz。不声明 Deep Color、xvYCC、扩展色彩空间、HBR 音频、One-Bit 音频、3D、4K×2K 或第二路模拟/未压缩数字视频输出。

GBA 默认硬件 XCI 的 OUTPUT_COLOR_MODE=0，只声明 RGB。其 CDF 字段 Source_HDMI_YCBCR、Source_Q_FullRange 和 Source_YQ_FullRange 均为 N。VIC 1 仍按时序默认使用 RGB Full；VIC 4、16、34 默认使用 RGB Limited（16～235）。EVIP 的参数化 YCbCr 和可选范围配置只作为模型配置测试，不代表 GBA 硬件声明。

## CDF、色彩和 AVI

CDF 声明必须绑定到实际构建、当前 VIC 和接收端 EDID。发送的 AVI 字段必须与实际像素编码和范围一致。

| VIC | 时序 | 色彩空间 | RGB 默认范围 |
| --- | --- | --- | --- |
| 1 | 640×480p VESA/VGA | sRGB（AVI C=00） | Full |
| 4 | 720p60 | BT.709 | Limited |
| 34 | 1080p30 | BT.709 | Limited |
| 16 | 1080p60 | BT.709 | Limited |

VIC 1 是 VESA/VGA 格式，默认色彩空间为 sRGB，AVI C[1:0]=00。VIC 4、16、34 使用 BT.709，AVI C[1:0]=10。BT.601/SMPTE 170M 的 AVI C[1:0]=01 只用于 CEA 480/576-line 格式；这些 VIC 不在当前声明中。VIC 1 的 RGB 默认使用 Full。其他已声明 CEA VIC 默认使用 Limited（16～235）。GBA 默认 XCI 的 Source_Q_FullRange=N，因此不声明可选 RGB Full。独立模型配置只有在 Source_Q_FullRange=Y 且接收端 VCDB QS=1 时，才可选择 Full。AVI Q 必须反映实际输出范围。

参数化 YCbCr 模型配置按 VIC 使用色彩空间：VIC 1 默认 sRGB，HD VIC 4、16、34 使用 BT.709。BT.601/SMPTE 170M 仅用于不在当前支持列表中的 CEA SD 模型向量。YCbCr 默认使用 Limited。只有 CDF 的 Source_YQ_FullRange=Y 且接收端 VCDB QY=1 时，模型配置才可选择 YCbCr Full。AVI YQ 必须与实际范围一致。接收端未声明 QY 时，必须使用 Limited。

## CTS 范围和发布门禁

CTS 7-1 DDC 属于系统集成检查。edid-system-integration 套件运行 EDID 解析器的主机测试。该测试不验证 DDC 总线、热插拔信号或真实接收端；这些仍需 BOARD_VERIFIED 证据。CTS 7-2～7-15 属于电气测量范围，需要物理夹具和实验室仪器，因此不在数字 CTS 套件中。该排除项不是因 CEC 不支持而判为 N/A。CTS 7-20 为保留编号，没有测试。

CTS 7-16～7-19、7-21～7-33 按当前声明纳入检查。7-22 仅在 Source 另有传输指定格式的模拟或未压缩数字视频输出时适用；本项目没有声明此类输出。7-34～7-40 按未声明的特性分别跳过。7-35 Gamut Metadata Transmission 与 7-40 Extended Colorimetry without xvYCC 是两个独立测试。

CTS 7-28 的模型检查覆盖 32、44.1、48、96、192 kHz LPCM 的 IEC 60958 采样率/原采样率状态位，并检查 B 位每 192 个双声道帧出现一次。tb_hdmi_audio_packets 提供 MODEL_EQUIVALENT 证据；真实 TMDS 捕获和 ATC 测试仍按对应证据标签单独记录。

发布必须运行 default、hdmi-source-digital-cts、audio-cts-long、edid-system-integration、audio-tone、host-tools、manifest-validation 和 iec60958。default 套件保留现有 scaler、AXI、BRAM、clock、mode 和主机测试；它排除 audio-cts-long 与 audio-tone。按路径创建的 fast plan 只运行匹配的定向套件，变更 fpga-project.toml 或 CTS 能力清单时运行 manifest-validation。发布运行默认回归、视频/音频 CTS 阶段、选定的 7-29/7-30 长测、EDID 解析器主机测试、host 工具测试和 tone WAV 工程回归。定向视频、音频和 IEC 60958 套件共享部分短测试，Flow 按精确逐 bench 指纹复用已通过结果。快速音频矩阵覆盖 4 个 VIC × 5 个采样率，共 20 个配置。所有长 CTS 测量都不属于默认快速回归。

CTS 音频长测按指定组合执行：

- 7-29 在 VIC 1 下测试 32、44.1、48 kHz，每组至少测量 2 秒。
- 7-30 在 VIC 1 下测试 192 kHz（组合 1）和 48 kHz（组合 2），每组至少测量 2 秒。抖动限值为一个水平行周期加一个音频样本周期。
- 现有的 VIC 1、48 kHz、10 秒测试同时覆盖 7-29 的 48 kHz 和 7-30 组合 2，测量时间超过 2 秒下限。
- VIC 1、96 kHz、2 秒为项目额外的高采样率包调度压力测试，用于防止样本包占满时隙并饿死 ACR/InfoFrame；它不是 CTS 7-29/7-30 的额外强制组合。
- 当前长测还包括 VIC 1 的 32、44.1、48、96、192 kHz 各 2.1 秒向量，以及 48 kHz 的 10.1 秒长窗；VIC 4、34、16 各增加 192 kHz 向量，作为 720p60、1080p30、1080p60 的工程扩展，不宣称为 CTS 7-30 额外强制组合。
- 项目增加严格裕量门槛：每个测量向量都必须满足 `peak_deviation < (2/3) * CTS_7_30_limit`。这个门槛严于 CTS 标准限值，不替代 CTS 的 `<=` 判据。
- 每个长测保存 Audio Sample Packet 轨迹。`tools/cts730_model.py` 用整数皮秒和有理数精确重算峰值、实际采样率与限值；`tools/validate_cts730_model.py` 将其与同一 RTL 日志交叉核对并执行严格 2/3 门槛。`audio-cts-long` 只有 RTL 测量和模型交叉核对都通过才算通过。
- `tools/run_cts730_flow_suite.py` 只回灌前次 `bench.json` 状态为 passed 且日志/轨迹哈希匹配的 bench 结果；`run_video_tests.py` 随后再按当前 RTL、bench 和 Vivado 指纹决定是否命中缓存。输入不匹配的 bench 会重新仿真。

## 证据标签

| 标签 | 含义 |
| --- | --- |
| MODEL_EQUIVALENT | RTL 或模型仿真证据，不能证明物理电气符合性或 HDMI 认证。 |
| BOARD_VERIFIED | 在指定硬件和构建上完成的可复现测量。 |
| TV_INTEROP_VERIFIED | 对指定电视、显示器和 EDID 组合完成的互操作验证。 |
| ATC_CERTIFIED | 指定授权产品和构建通过 HDMI 授权测试中心（HDMI Authorized Test Center，ATC）的正式测试。只有 ATC 正式结果可以使用此标签。 |

Flow 发布门禁要求数字模型测试通过。电气报告、板级测量、电视互操作和 ATC 认证需要各自的证据。tb_hdmi_source_protocol_monitor 提供 Extended Control Period 最小长度和 50 ms 节奏的 MODEL_EQUIVALENT 检查；这不替代物理测量或 ATC 测试。DVI/HDMI EDID 切换流程仍需要板级与接收端集成证据。
