# Zybo Z7-20 Vivado example

**English** · [简体中文](README.zh-CN.md)

GUI_1_1_0 preserves the historical 1.1.0 interface. Regenerate using a package matching VERSION. Legacy XCI files require replacement for VLNV 2.0.

From the repository root, prepare the catalog with component.xml and run the following command.

```sh
vivado -mode gui -source examples/vivado/zybo_z7_20/create_gui_project.tcl -tclargs build/fpga-flow/packages/ip_repo
```

The script rejects mismatched versions and existing output directories. Default output is `build/fpga-flow/gui-examples/zybo_z7_20_v<version>`. The four-mode block design exposes video, control, optional PCM, clocks and TMDS. Supply PS, DDR/VDMA, VPSS, DDC/EDID, constraints and bitstream separately. See [build instructions](../../../docs/build-and-use.md).
