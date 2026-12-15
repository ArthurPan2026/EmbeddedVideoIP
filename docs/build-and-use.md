# Build and integration

**English** · [简体中文](build-and-use.zh-CN.md)

Verify both [v2.0.0 packages](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/tag/v2.0.0) and follow [package setup](ip-package-quickstart.md). Reinstantiate 1.0.4 XCI files.

## Source build

Install Vivado 2025.2.1 with target device support, Python 3.15 and FPGAFlow. Run from the repository root.

```sh
fpga-flow --project fpga-project.toml plan
fpga-flow --project fpga-project.toml package --validate
fpga-flow --project fpga-project.toml sim
fpga-flow --project fpga-project.toml synth --part xc7z020clg400-1 --profile generic
fpga-flow --project fpga-project.toml release
```

Release produces local artifacts. Recalculate hashes after every repack including documentation changes. Preserve published assets.

Keep a single matching catalog instance. Generate the example with examples/vivado/zybo_z7_20/create_gui_project.tcl. Check capabilities and EDID first, then size, clocks, link and FIFO. See [ports](composite-ip-api.md) and [validation](validation.md).
