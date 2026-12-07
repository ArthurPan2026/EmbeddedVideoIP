# Zybo Z7-20 Vivado GUI example

This folder contains the source-controlled generator for a directly openable Vivado project using EmbeddedVideoIP 1.1.0 and VLNV panfpga.org:video:embedded_video_ip:2.0. The committed GUI_1_0_4 XPR remains a historical 1.0.4 example.

## Open the committed 1.1.0 project

Open `EmbeddedVideoIP_Zybo_Z7_20_GUI_1_1_0/EmbeddedVideoIP_Zybo_Z7_20_GUI_1_1_0.xpr` directly in Vivado. This self-contained example uses the packaged 1.1.0 IP repository, enables all four output modes and HDMI audio, and exposes the AXI video/audio, AXI-Lite, clock/reset and TMDS interfaces.

## Generate an 1.1.0 XPR

First build the 1.1.0 IP package, then run the generator from the EmbeddedVideoIP repository:

    vivado -mode gui -source examples/vivado/zybo_z7_20/create_gui_project.tcl -tclargs build/fpga-flow/packages/ip_repo

The script writes a fresh project beneath build/fpga-flow/gui-examples/zybo_z7_20_v1.1.0. It copies the package into the project, creates a Block Design with all four modes enabled, and refuses to overwrite an existing output directory.

The generated project demonstrates the single S_AXIS_VIDEO input, S_AXI, optional stereo PCM and TMDS interfaces. It does not include a Zynq Processing System, DDR/VDMA source, VPSS, DDC/EDID adapter, board constraints or a bitstream.

## Legacy example

The committed EmbeddedVideoIP_Zybo_Z7_20_GUI_1_0_4 project is preserved to inspect the 1.0.4 interface and its matching package. It cannot be upgraded into 1.1.0; create a new 2.0 IP instance and reconnect the consumer stream.
