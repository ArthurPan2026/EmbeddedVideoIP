# 构建和使用

[English](build-and-use.md) · **简体中文**

## 集成发布包

优先使用[正式版附件](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/tag/v2.0.0)。校验硬件和 PS 包后，按[接入步骤](ip-package-quickstart.zh-CN.md)配置 Vivado 与软件。1.0.4 的旧 XCI 需要重新实例化。

## 从源码构建

安装 Vivado 2025.2.1、目标器件支持、Python 3.15 与 FPGAFlow。在仓库根目录逐步核对清单、IP Catalog、仿真及综合结果。

```sh
fpga-flow --project fpga-project.toml plan
fpga-flow --project fpga-project.toml package --validate
fpga-flow --project fpga-project.toml sim
fpga-flow --project fpga-project.toml synth --part xc7z020clg400-1 --profile generic
fpga-flow --project fpga-project.toml release
```

最后一条命令用于本地发布验证和产物生成。重新打包后必须重新计算哈希，即使只修改了压缩包中的文档。不要用新包覆盖同名正式附件。

## 接入检查

确认 Block Design 中只有一个目标版本的 Catalog 实例。通过 examples/vivado/zybo_z7_20/create_gui_project.tcl 生成当前示例。联调时先核对能力掩码和 EDID，再检查帧尺寸、时钟、链路及 FIFO。参考[组合接口](composite-ip-api.zh-CN.md)与[验证方法](validation.zh-CN.md)。
