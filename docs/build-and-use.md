# Build and integration

**English** · [简体中文](build-and-use.zh-CN.md)

Verify both [v3.0.0 packages](https://github.com/ArthurPan2026/EmbeddedVideoIP/releases/tag/v3.0.0) and follow [package setup](ip-package-quickstart.md). Select TX or RX using the [manual](integration.md).

## Source build

Install Vivado 2025.2.1 with target device support, Python 3.15 and FPGAFlow 2.0.1. Use the `docs` extra, Pango, Noto Sans, Noto Sans CJK SC and DejaVu Sans Mono for PDF production. From the IP repository root, inspect the declared design, required evidence and delivery files before selecting a build.

```sh
fpga-flow doctor
fpga-flow ip review cdc
fpga-flow ip acceptance plan
fpga-flow ip docs review
fpga-flow ip delivery plan
fpga-flow plan
```

For [product guide](product-guide.md) changes, run `fpga-flow build --stage product_guides`. Review both PDF editions at their final size. They accompany the delivery as separate files. For targeted receiver and EDID simulation, run `fpga-flow validate --suite rx-edid`. Neither operation establishes routed timing.

## Build and audit a local delivery

Use `fpga-flow build --stage release --with-deps` for the hardware and driver packages. For a complete local delivery, review the following release plan, including simulations and timing stages. Replace `ID` with the returned plan identifier and `DIR` with the resulting delivery directory.

```sh
fpga-flow release-plan --version 3.0.0
fpga-flow release-run --plan-id ID
fpga-flow ip acceptance audit
fpga-flow ip delivery verify DIR
```

Resolve missing or stale evidence using the stage named in the audit. Recalculate hashes whenever a package changes, including documentation inside a ZIP. Preserve published assets. Board tests and external measurements have separate evidence.

## Integration checks

Keep a single matching catalog instance. Generate the example with examples/vivado/zybo_z7_20/create_gui_project.tcl. Check capabilities and EDID first, then size, clocks, link and FIFO. See [ports](composite-ip-api.md) and [validation](validation.md).
