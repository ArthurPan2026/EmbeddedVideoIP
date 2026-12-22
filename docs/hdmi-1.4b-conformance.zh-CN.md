# HDMI 1.4b 源端符合性

[English](hdmi-1.4b-conformance.md) · **简体中文**

能力清单位于 [contracts/hdmi_source_cts.json](../contracts/hdmi_source_cts.json)。清单记录本项目的 HDMI 声明、CTS 适用范围和证据要求。清单中的测试台名称是证据入口，不代表测试已经通过。

## 声明配置

时序包括 VIC 1（640×480p60，始终编入）、可选 VIC 4（720p60）、VIC 34（1080p30）和 VIC 16（1080p60）。HDMI-capable build 的 PS 在运行时选择 RGB 或 8-bit YCbCr 4:4:4。

音频格式为双声道 24-bit LPCM，采样率为 32、44.1、48、96 和 192 kHz。DVI-only build 不声明 HDMI packet/audio 能力。不声明 Deep Color、xvYCC、扩展色彩空间、HBR 音频、One-Bit 音频、3D、4K×2K 或第二路模拟/未压缩数字视频输出。

EVIP 1.1.2 的 DVI-safe startup 与 DVI-only build 强制使用 RGB。HDMI-capable build 根据 EDID 选择 DVI/HDMI 链路，并允许 PS 在接收端能力允许时选择 YCbCr 4:4:4；AVI InfoFrame 必须与实际色彩编码、colorimetry 和量化范围一致。

## 能力声明、色彩和 AVI

若消费产品提交 HDMI 能力声明，声明必须绑定到实际 EVIP 构建能力、当前 VIC 和接收端 EDID。发送的 AVI 字段必须与实际像素编码和范围一致。

| VIC | 时序 | 色彩空间 | RGB 默认范围 |
| --- | --- | --- | --- |
| 1 | 640×480p VESA/VGA | sRGB（AVI C=00） | Full |
| 4 | 720p60 | BT.709 | Limited |
| 34 | 1080p30 | BT.709 | Limited |
| 16 | 1080p60 | BT.709 | Limited |

VIC 1 是 VESA/VGA 格式，RGB 模式默认色彩空间为 sRGB（AVI C[1:0]=00）；VIC 4、16、34 在 RGB 模式下默认使用 BT.709（AVI C[1:0]=00）。当输出 YCbCr 4:4:4 时，依据 HDMI 1.4b 6.7.1 与 8.2.1，AVI C[1:0] 必须显式标出实际使用的转换矩阵（BT.601 为 01，BT.709 为 10，EC[2:0]=000）。RGB 量化范围按 HDMI 默认规则随 VIC 选择；如果应用选择其他 range，必须确认接收端 VCDB QS 声明允许该选择。AVI Q 必须反映实际输出范围。

YCbCr 模式按当前 VIC 和 XGUI colorimetry/range 设置生成 AVI InfoFrame。只有接收端 VCDB QY 允许时才选择 YCbCr 全范围；未声明时使用 Limited。DVI framing 必须使用 RGB。

## CTS 范围和发布门禁

CTS 7-1 DDC 属于系统集成检查。`edid-system-integration` 运行 EDID 解析和连接策略主机测试，覆盖畸形 EDID、DVI-only 接收端、读取失败回退和断连后的重新读取。实板验收需要 `BOARD_VERIFIED` 证据，包含 DDC 总线事务、HPD 拉低超过 100 ms 后重读 EDID，以及与实际接收端的互操作。CTS 7-2～7-15 属于电气测量范围，需要物理夹具和实验室仪器，因此不在数字 CTS 套件中。该排除项不是因 CEC 不支持而判为 N/A。CTS 7-20 为保留编号，没有测试。

CTS 7-16～7-19、7-21～7-33 按当前声明纳入检查。7-22 仅在 Source 另有传输指定格式的模拟或未压缩数字视频输出时适用；本项目没有声明此类输出。7-34～7-40 按未声明的特性分别跳过。7-35 Gamut Metadata Transmission 与 7-40 Extended Colorimetry without xvYCC 是两个独立测试。

CTS 7-28 的模型检查覆盖 32、44.1、48、96、192 kHz LPCM 的 IEC 60958 采样率/原采样率状态位，并检查 B 位每 192 个双声道帧出现一次。tb_hdmi_audio_packets 提供 MODEL_EQUIVALENT 证据；真实 TMDS 捕获和 ATC 测试仍按对应证据标签单独记录。

发布必须运行 audio-v3-xsim、audio-v3-formal、default、hdmi-source-digital-cts、audio-cts-long、edid-system-integration、audio-tone、host-tools、manifest-validation 和 iec60958。default 套件覆盖单路 AXI Video pass-through/尺寸监测、clock/mode、HDMI packet 和主机测试；已从 1.1.0 package 移除的 1.0.x scaler/source 核不属于发布回归。默认快速套件排除 audio-cts-long 与 audio-tone。按路径创建的 fast plan 只运行匹配的定向套件，变更 fpga-project.toml 或 CTS 能力清单时运行 manifest-validation。发布运行默认回归、视频/音频 CTS 阶段、选定的 7-29/7-30 长测、EDID 解析器主机测试、host 工具测试和 tone WAV 工程回归。定向视频、音频和 IEC 60958 套件共享部分短测试，Flow 按精确逐 bench 指纹复用已通过结果。快速音频矩阵覆盖 4 个 VIC × 7 个采样率，共 20 个配置。所有长 CTS 测量都不属于默认快速回归。

CTS 音频长测按指定组合执行：

- 7-29 在 VIC 2（720×480p）下测 32、44.1、48 kHz，三档是本项目的覆盖选择。
- 7-30 选 VIC 1（640×480p）192 kHz 和 VIC 2（720×480p）48 kHz。后者与 7-29 共用轨迹，四个窗口各 2.1 秒。
- 日常按改动选 `audio-v3-xsim`（六项管理音频测试）或 `audio-smoke`（含 28 个静态组合）。发布时 `audio-cts-long` 逐条复核上游输出哈希，再由独立模型检查四条轨迹。
- VIC 1、96 kHz、2 秒为项目额外的高采样率包调度压力测试，用于防止样本包占满时隙并饿死 ACR/InfoFrame；它不是 CTS 7-29/7-30 的额外强制组合。
- VGA 多档压力、10.1 秒耐久、高分辨率压力和异步源诊断分别用 `audio-cts-vga`、`audio-cts-soak`、`audio-cts-hd`、`audio-cts-async` 显式触发。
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

Flow 发布门禁要求数字模型测试通过。`tb_hdmi_source_protocol_monitor` 平行运行两套检查：串行接收端从 TMDS 差分输出恢复符号，验证四个 VIC 的 HDMI RGB 链路和 VIC 1 的 DVI 链路，核对 DE/HSYNC/VSYNC 时序、逐像素 RGB、AVI/Audio InfoFrame 两帧间隔、ECP 间隔，并强制执行 CTS 7-17 普通控制段不少于 12 TPIXEL 的门槛；并行符号监测器同步核对扩展控制周期最小长度与 50 ms 节奏。

Phase 2 补充了三项数字 CTS 专项测试台：`tb_cts_protocol_full_compliance`（覆盖 4 个 VIC × 16 组链路/色彩/音频速率的 64 例稳态全合规矩阵）、`tb_cts_dynamic_transitions_stress`（四档模式切换、HDMI/DVI 往返与锁超时恢复）以及 `tb_cts_audio_async_drift_and_underflow`（±500/+1000 ppm 异步音频时钟漂移、下溢与满背压恢复）。运行 `tools/generate_cts_verification_matrix.py` 可基于正式 `bench.json` 与 `run.log` 的 SHA-256 校验结果生成 [docs/cts-1.4b-verification-matrix.md](cts-1.4b-verification-matrix.zh-CN.md)。上述仿真均只产生 `MODEL_EQUIVALENT` 证据；电气报告（CTS 7-2～7-15）、DVI/HDMI EDID/HPD 板级切换（CTS 7-1）、电视互操作和 ATC 认证各自需要对应证据。

回归结束后使用独立路径生成待审报告。省略输出路径会覆盖英文快照。

```sh
python3 tools/generate_cts_verification_matrix.py --output build/cts-matrix-review.md
```

## CTS 7-30 相位累加调度

### 目标与判据

本设计针对 HDMI 1.4b CTS 7-30 的 LPCM 采样间隔峰值偏差。标准限值为一个水平行周期加一个实际音频采样周期：

```math
J_{\mathrm{CTS}} = T_H + T_{S,\mathrm{actual}}, \qquad
J_{\mathrm{measured}} = \frac{T_{\max}-T_{\min}}{2}.
```

CTS 通过条件是 `J_measured <= J_CTS`。项目另外采用更严格的裕量目标：

```math
J_{\mathrm{measured}} < \frac{2}{3}J_{\mathrm{CTS}}.
```

严格小于号是项目的预留裕量要求，不是 HDMI 1.4b 的替代限值或正式认证结论。验证范围以项目所持《HDMI Specification 1.4b》和《CTS 1.4b》为规范依据；本仿真只验证数字协议与源端采样包时序，不覆盖电气层测试。

### 相位累加器模型

设像素时钟为 `F_pix`，PCM 输入采样率为 `F_s`。每个像素时钟沿累计一个采样率单位；提交含 `q` 个音频样本的数据岛时，扣除 `q * F_pix`：

```math
E_{k+1}=E_k+F_s-I_k q_k F_{pix},
```

其中 `I_k` 在数据岛真正提交时为 1，否则为 0。于是经历 `m` 个像素时钟、发送 `N` 个样本后：

```math
E = mF_s-NF_{pix}.
```

`E/F_pix` 表示按当前时钟比应累计的样本数误差。选择包长时，不使用整数除法计算分数采样率的周期，而是用阈值比较得到 `q = floor(E/F_pix)`，再限制到 1 至 4，并裁剪到已缓冲样本数。只要有样本且存在可用音频数据岛，至少提交一个样本；多余样本留在源缓冲区，按之后的可用时隙补偿相位误差。相位误差在像素复位、音频停用、模式参数改变时清零。

这是一阶离散时间误差反馈：时钟比的分数部分留在累加器中，后续包长在 1–4 个样本之间调整，使长期发送样本数跟随输入采样率。RTL 同时统计下溢、输入丢弃、样本序号和 IEC 60958 B 标记，CTS 长测要求这些计数均为零且样本最终排空。

### 时隙调度约束

相位累加器只决定样本包的样本数，不自行安排 HDMI 包的开始位置。三槽调度仍由真实行调度器决定，并为 ACR、AVI、Audio InfoFrame 和 ECP 保留各自的预约机会。ECP 周期性省略中间槽；长测同时检查 ECP 间隔、包 BCH 和视频同步。

RTL 的 `packet_island_committed` 表示数据岛已跨过可回滚边界。样本队列只在该提交事件上出队，避免包预取、取消或时序回退造成丢样或重复出队。

### 精确计算与闭环

`tools/cts730_model.py` 从 RTL 输出的包轨迹计算 CTS 7-30。时间戳以整数皮秒读取，实际样本周期和 CTS 限值用有理数计算；一个 Audio Sample Packet 内的有效样本采用该包第一个有效 payload 时间戳，这与测量 bench 的时间定义一致。模型核对连续样本序号、包内样本数、B 标记、实际 `Fs`、峰值偏差和限值。

`tools/validate_cts730_model.py` 再把模型结果与同一 XSim run 的 `run.log` 逐项对比，并用精确有理数判断严格的 2/3 项目门槛。小型穷举用例将包长动态规划结果与所有合法包长序列进行比较，用来检查搜索器的闭环一致性。

项目 CTS suite 保存每个 bench 的原始 CSV 轨迹和 RTL 日志。这样可以复算结果，不必依赖控制台摘要；任何模型和 RTL 数值不符、样本计数不符、B 标记错误或 2/3 裕量未达到都会使 suite 失败。

### 正式 Flow/XSim 结果

`audio-cts-long` 的 Flow run `20261205T150653Z-e6f5da59b2` 完成 9 个 RTL bench；后续 `audio_cts_model_crosscheck` run `20261205T150659Z-7ba421c7a4` 用每个 bench 保存的轨迹和日志逐项重算。表中“裕量”是 `(2/3) * CTS_limit - peak_deviation`，正数表示严格满足项目目标。

| 视频时序 / 采样率 | 测量窗 | 峰值偏差 (µs) | CTS 7-30 限值 (µs) | 峰值 / 限值 | 低于 2/3 目标的裕量 (µs) |
| --- | ---: | ---: | ---: | ---: | ---: |
| VIC 1 / 32 kHz | 2.1 s | 14.092195 | 63.022804 | 22.36% | 27.923008 |
| VIC 1 / 44.1 kHz | 2.1 s | 27.188452 | 54.448364 | 49.93% | 9.110457 |
| VIC 1 / 48 kHz | 2.1 s | 16.194090 | 52.606219 | 30.78% | 18.876723 |
| VIC 1 / 96 kHz | 2.1 s | 20.974873 | 42.189583 | 49.72% | 7.151516 |
| VIC 1 / 192 kHz | 2.1 s | 24.244136 | 36.981317 | 65.56% | 0.410075 |
| VIC 1 / 48 kHz | 10.1 s | 26.494037 | 52.606262 | 50.36% | 8.576805 |
| VIC 4 / 192 kHz | 2.1 s | 11.133827 | 27.430550 | 40.59% | 7.153206 |
| VIC 34 / 192 kHz | 2.1 s | 16.716734 | 34.837958 | 47.98% | 6.508571 |
| VIC 16 / 192 kHz | 2.1 s | 7.043764 | 20.023143 | 35.18% | 6.304998 |

9/9 向量同时满足标准限值和严格小于 2/3 的项目目标。余量最窄的是 VIC 1、192 kHz：峰值为限值的 65.56%，低于项目目标线 0.410075 µs。RTL 与精确模型在 `Fs`、峰值和限值上均匹配到 RTL 日志的显示精度；9 个向量的样本序号错误和 B 标记错误均为 0。

### 与完整 HDMI 合规的边界

CTS 7-30 的数字仿真通过只表示本测试窗口下的采样间隔误差满足判据。它不证明 HDMI 电气层合规，也不单独证明完整音视频延迟、接收端兼容性或显示器端听感。报告必须把仿真测量、Vivado 时序报告和板端验证分别记录。
