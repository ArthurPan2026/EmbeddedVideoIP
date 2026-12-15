# Zybo Z7-20 Vivado 示例

[English](README.md) · **简体中文**

目录内的 GUI_1_1_0 工程用于查看历史 1.1.0 接口。当前实例请使用与仓库 VERSION 一致的 IP 包重新生成。旧版 XCI 不能直接升级到 VLNV 2.0。

在仓库根目录准备包含 component.xml 的 IP 仓库后运行以下命令。

```sh
vivado -mode gui -source examples/vivado/zybo_z7_20/create_gui_project.tcl -tclargs build/fpga-flow/packages/ip_repo
```

脚本读取 VERSION，拒绝包版本不符或输出目录已存在的情况。默认输出位于 `build/fpga-flow/gui-examples/zybo_z7_20_v<版本>`。生成的 Block Design 启用四种输出模式，展示视频、控制、可选 PCM、时钟和 TMDS 端口。

该示例不包含 Zynq PS、DDR/VDMA 视频源、VPSS、DDC/EDID 适配、板级约束和 bitstream。参阅[构建与使用](../../../docs/build-and-use.zh-CN.md)。
