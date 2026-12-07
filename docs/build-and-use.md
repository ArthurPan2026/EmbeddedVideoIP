# Build and Use EmbeddedVideoIP

## Requirements

- Vivado 2025.2.1 for package, Catalog, example project, synthesis and implementation checks.
- Python 3.15 through the configured uv environment for host tests and release tools.
- The target FPGA board and its clock/pin constraints for board-level validation.

AMD licensed tools are not downloaded by the project. The tool host must already provide Vivado.

## Repository workflow

The FPGAFlow manifest declares the active package, host tests, RTL benches and release gates. Run the plan to see selected stages and source fingerprints. Use fast mode for focused edits; use release mode for complete acceptance.

Typical commands:

    fpga-flow --project fpga-project.toml plan
    fpga-flow --project fpga-project.toml package --validate
    fpga-flow --project fpga-project.toml sim
    fpga-flow --project fpga-project.toml synth --part xc7z020clg400-1 --profile generic
    fpga-flow --project fpga-project.toml release

The generic synthesis profile includes all four EVIP output modes. Additional synthesis profiles cover DVI-only, HDMI audio and YCbCr configurations. Synthesis results describe EVIP only; VPSS resource and timing reports must come from the consumer project.

Build output is written under build/fpga-flow. Package generation builds VLNV 2.0 from the canonical source and checks registered files. The release stage creates the hardware IP ZIP, the Zynq-7000 PS C library ZIP and SHA256SUMS.

## Consumer integration

The consumer converts its source to the AMD AXI4-Stream Video contract: 24-bit RBG, one pixel per beat, SOF in TUSER[0], EOL in TLAST and standard TREADY backpressure. When scaling is needed, the consumer configures AMD VPSS Scaler Only upstream and ensures its output dimensions equal the selected EVIP VIC.

The consumer platform adapter handles HPD/DDC/EDID. Application order:

1. Read the sink EDID and select a compiled mode.
2. Configure source or VPSS output format and size.
3. Commit output mode, DVI/HDMI link, runtime RGB/YCbCr choice and optional audio using VideoOut_ConfigureMode.
4. Poll status and inspect frame-size errors.

For invalid EDID/DDC after three retries with HPD high, VideoOut_UpdateConnection returns a VIC 1 DVI-safe fallback request. Configure the source/VPSS to 640x480 before committing it. HPD low instead disables input and waits.

See [the composite API](composite-ip-api.md), [register map](register-map.md), [migration guide](compatibility.md) and [VPSS consumer contract](vpss-integration.md).
