# Build and integration

**English** · [简体中文](build-and-use.zh-CN.md)

Verify both [v2.1.0 packages](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/tag/v2.1.0) and follow [package setup](ip-package-quickstart.md). Select TX or RX using the [manual](integration.md).

## Source build

Install Vivado 2025.2.1 with target device support, Python 3.15 and FPGAFlow. Run from the repository root.

```sh
fpga-flow --project fpga-project.toml doctor
fpga-flow --project fpga-project.toml plan
fpga-flow --project fpga-project.toml build --stage release --with-deps
```

Release produces local artifacts. Recalculate hashes after every repack including documentation changes. Preserve published assets.

Keep a single matching catalog instance. Generate the example with examples/vivado/zybo_z7_20/create_gui_project.tcl. Check capabilities and EDID first, then size, clocks, link and FIFO. See [ports](composite-ip-api.md) and [validation](validation.md).
