# 2026-12-02 EmbeddedVideoIP dev.18 验证记录

## 版本与源码身份

版本为 `0.3.0-dev.18`，Vivado `coreRevision` 为 `19`，VLNV 为 `panfpga.org:video:embedded_video_ip:1.0`。canonical RTL/XDC 源码 SHA-256 为 `5e3e4478468bd08d10808939965d2da4dbc91e31a314e126433fc307ae8b9232`。

打包时，`RELEASE-METADATA.json` 记录仓库 HEAD `bd3477b2894094f9e86a8acca9761fcb6d11a000`。实际 dev.18 源码由上述 canonical SHA-256 固定，并已提交至 `436334067304ca5ea85f68406ff5d6678821a171`。

## XSim、主机测试与打包

Vivado 版本为 2025.2.1，FPGAFlow 版本为 0.3.0。sim run `20261201T225159Z-da80e4a2c5` 成功，30 个 RTL bench 中，21 个由逐项指纹及产物哈希验证后复用，9 个重新运行。`VIDEO_TESTS_PASS` 成功标记通过。42 项主机测试通过。

package run `20261202T031131Z-727e976859` 和 release run `20261202T031226Z-2104480720` 成功。XSim cache run `20261202T031127Z-d2b7210677` 复核了 30 个 bench 的有效结果。

| 产物 | SHA-256 |
|---|---|
| `EmbeddedVideoIP-0.3.0-dev.18-vivado-2025.2.1.zip` | `d475999f81665e3438df5466827b83b36ea801a4572980c2cfe1261ef95b263f` |
| `EmbeddedVideoIP-PS-Zynq7000-0.3.0-dev.18.zip` | `3e3af22cacff910cd5f8f69871c8ec6e9cd51dcc5fd95000623d811b11078d9d` |
| `SHA256SUMS` | `9ab4cf30558a20bceef4c42844f1f52f4a7cc2e5e9febee7dc76fdbe8ac7a77d` |

## canonical package 快照

`ip_repo/panfpga/embedded_video_ip/` 已从 package run 的生产目录同步。35 个文件与 package 阶段产物逐文件一致，`coreRevision=19`，目录树 SHA-256 为 `c296bbfa5a4b22e9d3ca2da42ba21d80c860dc3ce832ea7fdef7135e7a16a6fe`。

GBA dependency lock 记录硬件 IP ZIP SHA-256、PS ZIP SHA-256，以及两个导入目录树哈希。GBA 当前 hardware IP 树为 `badd9e7f77a76efa61eb667f20718399589b0d9d017179f78b26e2e9a0a02d8c`，PS 库树为 `21bfde9676a7eabf59eee284128511a135a16c676ba6832269756d98318b144d`。

## 相关验证记录

GBA 在 1080p60 的实现门禁、资源、四模式采集、QSPI 写入和诊断快照验证见 [2026-12-02 板上验证记录](https://github.com/ArthurPan2026/GBA-Zynq7020/blob/main/docs/validation-2026-12-02-board-verification.md)。较早的 dev.15 记录保留在[历史验证文档](validation-2026-11-25.md)。
