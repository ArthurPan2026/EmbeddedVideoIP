# 构建和使用

[English](build-and-use.md) · **简体中文**

## 集成发布包

优先使用[正式版附件](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/tag/v2.1.0)。校验硬件和 PS 包后，按[接入步骤](ip-package-quickstart.zh-CN.md)配置 Vivado 与软件。按[集成手册](integration.zh-CN.md)选择 TX 或 RX。

## 从源码构建

安装 Vivado 2025.2.1、目标器件支持、Python 3.15 与 FPGAFlow 1.5.0。生成 PDF 还需要 `docs` 扩展、Pango、Noto Sans、Noto Sans CJK SC 和 DejaVu Sans Mono。在 IP 仓库根目录先核对设计声明、验收证据要求及交付文件，再选择构建范围。

```sh
fpga-flow doctor
fpga-flow ip review cdc
fpga-flow ip acceptance plan
fpga-flow ip docs review
fpga-flow ip delivery plan
fpga-flow plan
```

修改[产品手册](product-guide.zh-CN.md)后执行 `fpga-flow build --stage product_guides`，按成品尺寸检查中英文 PDF。两份手册作为独立文件随包交付。只检查接收端和 EDID 仿真时，运行 `fpga-flow validate --suite rx-edid`。两项检查均不覆盖布线后时序。

## 本地交付与审计

仅生成硬件和驱动包时，执行 `fpga-flow build --stage release --with-deps`。完整交付时，先审查下列发布计划中的仿真和时序等阶段。将 `ID` 替换为返回的计划标识，将 `DIR` 替换为实际交付目录。

```sh
fpga-flow release-plan --version 2.1.0
fpga-flow release-run --plan-id ID
fpga-flow ip acceptance audit
fpga-flow ip delivery verify DIR
```

证据缺失或过期时，按审计结果定位相应阶段。重新打包后必须重新计算哈希，即使只修改了压缩包中的文档。保留已发布的正式附件。实板测试与外部仪器测量须分别核实。

## 接入检查

确认 Block Design 中只有一个目标版本的 Catalog 实例。通过 examples/vivado/zybo_z7_20/create_gui_project.tcl 生成当前示例。联调时先核对能力掩码和 EDID，再检查帧尺寸、时钟、链路及 FIFO。参考[组合接口](composite-ip-api.zh-CN.md)与[验证方法](validation.zh-CN.md)。
