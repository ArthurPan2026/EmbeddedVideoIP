# EmbeddedVideoIP V2.1 HDMI 1.4b 非电气验证指南

[English](evip-cts-v2.1.md) · **简体中文**

## 如何读结果

在证据包中先看 report/matrix.zh.md 和 report/audit.json。第 7、8 章共 71 个编号，表内页码依次为 PDF 页和印刷页。原始观测保存在 board/，镜像按用途存放在 images/，仿真输出位于 rtl/。report/archive-paths.json 可查原工程路径。SHA256SUMS 记录所有归档文件摘要，清单自身由压缩包外部哈希保护。

SIM_ONLY 表示列出的 RTL 仿真及独立模型检查通过。BOARD_ONLY 表示特定回环工况通过。MODEL_EQUIVALENT 表示数字模型覆盖的部分。PARTIAL 表示仍有明确的步骤未完成。NOT_APPLICABLE 依赖本次能力声明及实读 EDID。EXCLUDED_ELECTRICAL 和 RESERVED 不计入非电气范围。每项证据只支持列明的检查。矩阵按项目归纳输入和判据，详细操作仍以原件为准。第 9 章中继器及其他设备类别不属于本 IP 的角色。

## 测试平台

Zybo Z7-20 的 HDMI OUT 用线缆接回 HDMI IN。XSDB 经 JTAG 下载易失性镜像并读取 USER1 快照。板上固定计数器核对锁定、几何、逐像素数据、音频样本、包、帧首行末、丢帧和纠错。主镜像以 48 kHz RGB 检查九种时序，1080p60、720p50、其余各档分别观察 24、12、8 秒。遍历九种模式间 72 条有向边。另四种采样率和 YCbCr 4:4:4 保留至少半秒计数门槛。独立标清参考源检查 4 种制式及画幅各 3 个编码。DVI 路径测试停钟、HPD 和重新读 EDID。

密集岛发生器不使用正式调度器。VGA 每帧 730 岛、2920 包，控制段为 12 或 13 个字符。压力源使用 480p、48 kHz、1 kHz、−20 dBFS 立体声，验证两组极限 N 和一组抖动。XSim 核对包型、IEC 帧标、正弦样本和抖动跨度。部分编码模块与 DUT 共用，两端共板，波形检查点位于数字逻辑内部。8-20 的测频、选档和逐像素测试分开运行，FIFO 使用模型，30 Hz 上下限由 60 Hz 折半。模拟 PHY 电气指标及外部 1 ppm 独立仪器偏差不在本阶段范围内；独立物理双晶振偏差另由下述 PS+PL 硬件工程实测补充。

## 复现步骤

使用工程根目录，Vivado、Vitis 2025.2.1、Python 3.15、GCC、Icarus 和 Verilator 5.054。先恢复同一批构建报告与镜像。在本机 JTAG 独占、回环已接好时运行以下命令。该操作覆盖板上的易失性配置，结束时保留主回环。

```sh
python3.15 tools/evip_accept.py
```

入口先运行 300 秒限时实板及补充检查，再单独执行日志负例和证据审计。若使用再优化的镜像，按 invocation.json 末尾参数覆盖对应路径。完整重建与长仿真需单独安排。在独立 build 子目录调用 vivado -mode batch -source ../../tools/evip_loopback.tcl -tclargs 后附 audio 192000 等参数，具体以各 vivado.log 的 Command line 为准。TX/RX 独立实现使用 evip_direction.tcl。检查时序、布线、CDC 和 skew，WNS 至少 0.500 ns、WHS 至少 0.200 ns。已知最小周期例外按器件和路径逐条校验，仍需独立器件工作条件评估。

准备常规 XSim 回归时从工程清单选取非 CTS730 项。长仿真使用 tools/evip_long.py，默认九组正式 phase，另按名称运行历史对照。tools/evip_sd_acr.py 补四组 VIC 2。`tools/evip_frequency.py` 的输出目录取 `tools/evip_raster.py` 中的 `out`，随后运行 tools/evip_raster.py 生成 18 个数字边界点。以上脚本均由 python3.15 运行。仅复核已有数据可运行 python3.15 tools/evip_cts_report.py build/V2.1-audit --board 加对应 suite 路径。重新归档用 python3.15 tools/evip_evidence.py。

## V2.1 深度合规核查（独立模型、ACR 恢复、EDID 与双晶振实测）

- **RX 解码加固与独立 HDMI 1.4b 线缆审计**（`ip/video_pipeline_1_0/hdl/evip_rx_decode.sv`、`tools/hdmi14b_independent_model.py`、`tools/audit_wire_and_rx.py`、`tools/tb_evip_wire_dump.sv`、`tools/tb_evip_rx_from_model.sv`）：严格区分视频前导与数据岛前导、`Layout 0` 合法子包掩码、`CTS=0`/`N=0` ACR 保留、`Set/Clear_AVMUTE` 互斥及 `sample_flat=1` 奇偶纠错抑制。独立 Python 模型审计 TX DDR 差分线转储 6 组工况（VGA 48 kHz RGB、480p 192 kHz 限幅 YCbCr、720p 44.1 kHz 限幅 RGB、1080p 96 kHz 全/限幅 YCbCr、VGA DVI）全数零误码；并向带真实 `xpm_fifo_async` 的 RX 注入 707,432 向量（覆盖 6 种色彩/量化矩阵及单比特纠错 `corrected=2`、不可纠拒绝 `errors=3`、BCH/前导/AVMUTE/Layout 0 负例），全数通过。
- **音频 ACR 时钟恢复与位宽边界**（`tools/tb_evip_rx_acr_recovery.sv`）：闭环仿真 TX 差分线 → `evip_rx_decode` → 数字 ACR NCO（`128×fS = f_TMDS×N/CTS`）与 512 深度弹性 FIFO，覆盖 `32/44.1/48/96/192 kHz`、192 kHz 下 `±1000 ppm` 频偏、`VGA→720p→480p` 在线切换，以及直注极限 `N`（`4096/20480`）、跟踪 `CTS=26973` 与 16/20/24-bit LPCM（`C[35:32]=0x2/0xA/0xB`），共 8 组场景与直注检查全通。同步记录设计架构边界：当前 TX `hdmi_pcm_packet_source`（`USE_PACKET_PHASE_CREDIT=1`）按标称速率发包并通过 16 项异步 FIFO 吸收短期抖动/微偏（实测 `+1000 ppm` 12k 样本内水位升至 15/16 无溢出）同时发送静态 `CTS`；持续大样本非相干音频频偏长期运行须依赖动态 `CTS` 量测方案。
- **极值 EDID / E-DDC 边界**（`tools/tb_evip_rx.sv`、`tools/check_rx_edid.py`、`tests/host/test_video_edid.c`）：验证 `VCDB` 量化可选位 `QY/QS`、256 块 Block Map 扩展解析、延迟 HPD 切页机制及 256 字节 DDC 回读（`PASS 64 BCH bits, ...` 与主机 C99 `-Werror` 全通）。
- **Zybo Z7-20 PS+PL 双晶振异步硬件实测**（`tools/evip_dual.sv`、`tools/evip_dual.tcl`）：将硬件工程扩展为 PS7 `FCLKCLK[0]`（33.3333 MHz 晶振，SLCR `IO_PLL=0x0001A008`、`FPGA0=0x00101800` 输出 `325/9 MHz`）驱动 PCM 与 `ps_read_pll`（`173.333333 MHz`），与 PL 125 MHz `K17` 晶振完全异步；经格雷码与 2-FF 同步修复后实现 `WNS = 0.891 ns`、`WHS = 0.351 ns`、`CDC-1 = 0`、`CDC-4 = 0`、`CDC-10 = 0`、零布线错误及 21 处已核对 PHY 例外。JTAG 启动下启用 Zynq `SLCR LVL_SHFTR_EN = 0xF` 后实测 10.0588 s 窗口：`ps_vs_pl_ppm = +72.141 ppm`、`audio_fs = 48003.52 Hz`，并连续通过 `1080p60` 至 `vga` 全部 9 种格式零误码硬件环回验证。

## 修复和限制

- 修正 SD 第二岛尾保护带与视频前导冲突、720p50 长消隐计数截断和无效 VIC 的 CTS。96 kHz 增益完成与取样重合时延后一拍重试。
- 7-29 采用 480p。7-30 第一组选择并列最高的 VGA 192 kHz，第二组选 480p 48 kHz。附加测试的 480p 192 kHz 峰值为 20.317130 µs，逐像素检查扩展控制间隔。
- 三个 VGA 192 kHz 对照配置显式关闭相位额度，固定槽配置还关闭分散调度。这些失败只适用于对照配置。量产集成须确认正式参数。测试音 WAV 来自 TX 仿真，左右反相，禁止以单声道混合判断静音。频谱数据仅针对数字文件。

## 集中人工和外设清单

1. 对照矩阵检查最终产品 CDF 和实际端口。7-1 使用可切换两块及四块的 EDID 模拟器，按原文设置负载并用 I²C 分析仪检查 HPD 低超过 100 ms 后完整读取、段选择和 SCL。线缆实读为两块，VSDB 长度为 5，四块当前仅主机模型。
2. 用外部 HDMI 编码、协议、图像、时序和音频分析仪依次复测源端。7-29 使用 1 ppm 时基，保留 N、CTS、实际样本率和时间戳。用独立信号源检查接收端启动、包型、色彩及 DVI，记录屏幕位置、宽高比、颜色、闪烁和杂点。
3. 8-20 逐项注入 frequency.json 的上下限并实测时钟，目标精度 ±0.05%。先确认接收 PHY 额定条件，尤其 149.2425 MHz，不把额定频点的例外扩展到边界。
4. 8-21 至 8-23 接入带物理再生时钟和实际播放端的系统。依次核对 minN、maxN、jitter 及各声明采样率，记录时钟、左右声道、静音、爆音、破音和短时中断。每项记录设备、校准日期、镜像哈希、观察者、时间、原始数据和结论。
