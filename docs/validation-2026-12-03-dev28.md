# 2026-12-03 EmbeddedVideoIP dev.28 验证记录

## 源码与发布身份

| 项目 | 值 |
|---|---|
| 版本 / coreRevision | `0.3.0-dev.28 / 29` |
| VLNV | `panfpga.org:video:embedded_video_ip:1.0` |
| canonical source commit | `12a3e9f257a09e27dff2ede387f886e49d6e69ff` |
| canonical RTL/XDC SHA-256 | `4ebc08c85499e7cb7eb98e143c8d292324a8fca016b09b202f28dc267f674bef` |
| Vivado / FPGAFlow | `2025.2.1 / 0.3.1` |

canonical `ip_repo/` 快照与验证过的 package 阶段输出一致，共 47 个文件；package 阶段输出树 SHA-256 为 `225e32c60161ecefe7fbdfff7a487dcfe4d5a1373ba372924c1cbff603cbc9bb`。

之前的 dev28 release ZIP 在工作树 `ca2507ffcec8170d8454e849a9be0cdd0c4694d7` 打包，IP ZIP SHA-256 为 `c9e53030f32827a8cd10e8104a668911e22f2cf21e7f0cc20e72d96487f42254`。本次在 canonical 源码提交后刷新了 release metadata，dev28/coreRevision29、VLNV 和 RTL/XDC SHA 保持一致，`source_commit` 更新为上表提交。

## XSim、主机测试与 IP Catalog

- 全量 XSim/主机回归 run `20261202T194123Z-e39bca4ef9`：30 个 RTL bench 与 42 项主机测试通过，输出包含 `VIDEO_TESTS_PASS`。
- XSim 结果核验 run `20261203T012032Z-85d9dcb166`：30 个 bench 的指纹与产物 SHA-256 有效，缓存命中。
- IP package/catalog run `20261202T194210Z-0c2d8c5434`：组合 IP-XACT 包生成通过；Vivado Catalog 对 audio-off 与 audio-on profile 的验证均通过。

## 定向 release 阶段与 GBA 导入

FPGAFlow 0.3.1 workspace run `20261203T054812Z-d9261a1be3` 将 `canonical_release` 配为 `stage="release"`。release stage run `20261203T054813Z-90f184f54b` 只重建 ZIP 与 `SHA256SUMS`，依赖的 sim 与 package/catalog 产物经指纹和输出哈希校验后复用。

| 产物 | SHA-256 |
|---|---|
| `EmbeddedVideoIP-0.3.0-dev.28-vivado-2025.2.1.zip` | `d3e49493e4077fc40964fc344856b451b0ec034bfcfa2ccce11bdb5ac18188cf` |
| `EmbeddedVideoIP-PS-Zynq7000-0.3.0-dev.28.zip` | `23edf9e93923364624c89be88fa9a92ba9142004041867cb6125669ad5ca185e` |
| `SHA256SUMS` | `14094217a039c1fa8aed3f3b7c6239e3d76d908e84d9ed0f0ce611785a22c519` |

GBA 导入后的硬件 IP 树 SHA-256 为 `5feeac43659853f254950a31413d6c2df2d8398cb2198c2ebcacd25b770ee11d`，PS 库树 SHA-256 为 `21bfde9676a7eabf59eee284128511a135a16c676ba6832269756d98318b144d`。四模式 route、资源、采集和 QSPI 记录见[2026-12-03 GBA dev28 验证记录](https://github.com/ArthurPan2026/GBA-Zynq7020/blob/main/docs/validation-2026-12-03-dev28.md)。

## 架构图

README 与架构说明维护 8 组 `.drawio` / SVG 图源：系统音视频路径、缩放器 BRAM 预取、bank 所有权、AXI 背压、水平 X-DDA 读路径、时钟与复位、packet pipeline、行时隙与 packet offer 暂存。图源通过 Draw.io 结构验证并检查渲染结果；SVG 使用不透明白色背景。
