# Zybo Z7-20 Vivado GUI example — EmbeddedVideoIP 1.0.4

This directory contains a directly openable Vivado project for the EmbeddedVideoIP 1.0.4 composite IP. The target device is the Zybo Z7-20 Zynq-7000 part, xc7z020clg400-1. The project and package were generated with Vivado 2025.2.1.

## Open the project

Open this project file in Vivado:

    EmbeddedVideoIP_Zybo_Z7_20_GUI_1_0_4/EmbeddedVideoIP_Zybo_Z7_20_GUI_1_0_4.xpr

The XPR contains its Block Design, generated HDL wrapper, and a local copy of the 1.0.4 IP repository. It does not depend on the stale 0.3.0-dev.28 IP copy that was previously present in the repository root.

## Regenerate a separate copy

From the EmbeddedVideoIP repository root, run the project generator using the IP repository produced by the current package stage or extracted from the matching release ZIP:

    vivado -mode gui -source examples/vivado/zybo_z7_20/create_gui_project.tcl -tclargs /path/to/extracted/embedded-video-ip/ip_repo /path/to/new/EmbeddedVideoIP_Zybo_Z7_20_GUI_1_0_4

The generator creates an XPR, Block Design, wrapper, and local IP repository copy. It stops if the output directory already exists; use a new directory for another copy.

## XGUI pages

The customizer has Video, HDMI Output, and Advanced pages. Page tabs, parameter labels, and choice values use English for consistent rendering; section headings and tooltips show Chinese and English. Conditional parameters initialize from current choice values and update when their controlling option changes. When the source is fixed to BRAM RGB565, both format-selection parameters are disabled because that source has a fixed pixel format.

## Design scope

This is an IP integration shell for GUI inspection and as a starting point for a larger system. It exposes AXI-Lite control, VDMA and HLS video streams, PCM audio, TMDS, clocks, reset, and BRAM video-source pins. HDMI audio is enabled in this example instance to expose the audio configuration.

The project does not contain a Zynq Processing System, DDR/VDMA subsystem, video source, board pin assignments, or board-level timing constraints. It is not ready to generate a board bitstream until those system components and constraints are added. The example targets the current composite IP package for Zynq-7000 and does not claim Artix-7 support.

