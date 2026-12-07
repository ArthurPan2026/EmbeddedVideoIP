// Copyright 1986-2022 Xilinx, Inc. All Rights Reserved.
// Copyright 2022-2026 Advanced Micro Devices, Inc. All Rights Reserved.
// -------------------------------------------------------------------------------
// This file contains confidential and proprietary information
// of AMD and is protected under U.S. and international copyright
// and other intellectual property laws.
//
// DISCLAIMER
// This disclaimer is not a license and does not grant any
// rights to the materials distributed herewith. Except as
// otherwise provided in a valid license issued to you by
// AMD, and to the maximum extent permitted by applicable
// law: (1) THESE MATERIALS ARE MADE AVAILABLE "AS IS" AND
// WITH ALL FAULTS, AND AMD HEREBY DISCLAIMS ALL WARRANTIES
// AND CONDITIONS, EXPRESS, IMPLIED, OR STATUTORY, INCLUDING
// BUT NOT LIMITED TO WARRANTIES OF MERCHANTABILITY, NON-
// INFRINGEMENT, OR FITNESS FOR ANY PARTICULAR PURPOSE; and
// (2) AMD shall not be liable (whether in contract or tort,
// including negligence, or under any other theory of
// liability) for any loss or damage of any kind or nature
// related to, arising under or in connection with these
// materials, including for any direct, or any indirect,
// special, incidental, or consequential loss or damage
// (including loss of data, profits, goodwill, or any type of
// loss or damage suffered as a result of any action brought
// by a third party) even if such damage or loss was
// reasonably foreseeable or AMD had been advised of the
// possibility of the same.
//
// CRITICAL APPLICATIONS
// AMD products are not designed or intended to be fail-
// safe, or for use in any application requiring fail-safe
// performance, such as life-support or safety devices or
// systems, Class III medical devices, nuclear facilities,
// applications related to the deployment of airbags, or any
// other applications that could lead to death, personal
// injury, or severe property or environmental damage
// (individually and collectively, "Critical
// Applications"). Customer assumes the sole risk and
// liability of any use of AMD products in Critical
// Applications, subject only to applicable laws and
// regulations governing limitations on product liability.
//
// THIS COPYRIGHT NOTICE AND DISCLAIMER MUST BE RETAINED AS
// PART OF THIS FILE AT ALL TIMES.
//
// DO NOT MODIFY THIS FILE.

// MODULE VLNV: amd.com:blockdesign:embedded_video_ip_gui_example:1.0

`timescale 1ps / 1ps

`include "vivado_interfaces.svh"

module embedded_video_ip_gui_example_sv (
  (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi" *)
  (* X_INTERFACE_MODE = "slave s_axi" *)
  (* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME s_axi, DATA_WIDTH 32, PROTOCOL AXI4LITE, FREQ_HZ 100000000, ID_WIDTH 0, ADDR_WIDTH 6, AWUSER_WIDTH 0, ARUSER_WIDTH 0, WUSER_WIDTH 0, RUSER_WIDTH 0, BUSER_WIDTH 0, READ_WRITE_MODE READ_WRITE, HAS_BURST 0, HAS_LOCK 0, HAS_PROT 0, HAS_CACHE 0, HAS_QOS 0, HAS_REGION 0, HAS_WSTRB 1, HAS_BRESP 1, HAS_RRESP 1, SUPPORTS_NARROW_BURST 0, NUM_READ_OUTSTANDING 1, NUM_WRITE_OUTSTANDING 1, MAX_BURST_LENGTH 1, PHASE 0.0, CLK_DOMAIN embedded_video_ip_gui_example_aclk, NUM_READ_THREADS 1, NUM_WRITE_THREADS 1, RUSER_BITS_PER_BYTE 0, WUSER_BITS_PER_BYTE 0, INSERT_VIP 0" *)
  vivado_axi4_lite_v1_0.slave s_axi,
  (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_video" *)
  (* X_INTERFACE_MODE = "slave s_axis_video" *)
  (* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME s_axis_video, TDATA_NUM_BYTES 3, TDEST_WIDTH 0, TID_WIDTH 0, TUSER_WIDTH 1, HAS_TREADY 1, HAS_TSTRB 0, HAS_TKEEP 0, HAS_TLAST 1, FREQ_HZ 100000000, PHASE 0.0, CLK_DOMAIN embedded_video_ip_gui_example_aclk, LAYERED_METADATA undef, INSERT_VIP 0" *)
  vivado_axis_v1_0.slave s_axis_video,
  (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_audio_pcm" *)
  (* X_INTERFACE_MODE = "slave s_axis_audio_pcm" *)
  (* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME s_axis_audio_pcm, TDATA_NUM_BYTES 6, TDEST_WIDTH 0, TID_WIDTH 0, TUSER_WIDTH 0, HAS_TREADY 1, HAS_TSTRB 0, HAS_TKEEP 0, HAS_TLAST 0, FREQ_HZ 100000000, PHASE 0.0, CLK_DOMAIN embedded_video_ip_gui_example_audio_pcm_clk, LAYERED_METADATA undef, INSERT_VIP 0" *)
  vivado_axis_v1_0.slave s_axis_audio_pcm,
  (* X_INTERFACE_IGNORE = "true" *)
  output wire tmds_tx_clk_p,
  (* X_INTERFACE_IGNORE = "true" *)
  output wire tmds_tx_clk_n,
  (* X_INTERFACE_IGNORE = "true" *)
  output wire [2:0] tmds_tx_data_p,
  (* X_INTERFACE_IGNORE = "true" *)
  output wire [2:0] tmds_tx_data_n,
  (* X_INTERFACE_IGNORE = "true" *)
  input wire aclk,
  (* X_INTERFACE_IGNORE = "true" *)
  input wire aresetn,
  (* X_INTERFACE_IGNORE = "true" *)
  input wire hdmi_ref_clk,
  (* X_INTERFACE_IGNORE = "true" *)
  input wire audio_pcm_clk
);

  embedded_video_ip_gui_example inst (
    .s_axi_awaddr(s_axi.AWADDR),
    .s_axi_awvalid(s_axi.AWVALID),
    .s_axi_awready(s_axi.AWREADY),
    .s_axi_wdata(s_axi.WDATA),
    .s_axi_wstrb(s_axi.WSTRB),
    .s_axi_wvalid(s_axi.WVALID),
    .s_axi_wready(s_axi.WREADY),
    .s_axi_bresp(s_axi.BRESP),
    .s_axi_bvalid(s_axi.BVALID),
    .s_axi_bready(s_axi.BREADY),
    .s_axi_araddr(s_axi.ARADDR),
    .s_axi_arvalid(s_axi.ARVALID),
    .s_axi_arready(s_axi.ARREADY),
    .s_axi_rdata(s_axi.RDATA),
    .s_axi_rresp(s_axi.RRESP),
    .s_axi_rvalid(s_axi.RVALID),
    .s_axi_rready(s_axi.RREADY),
    .s_axis_video_tdata(s_axis_video.TDATA),
    .s_axis_video_tlast(s_axis_video.TLAST),
    .s_axis_video_tuser(s_axis_video.TUSER),
    .s_axis_video_tvalid(s_axis_video.TVALID),
    .s_axis_video_tready(s_axis_video.TREADY),
    .s_axis_audio_pcm_tdata(s_axis_audio_pcm.TDATA),
    .s_axis_audio_pcm_tvalid(s_axis_audio_pcm.TVALID),
    .s_axis_audio_pcm_tready(s_axis_audio_pcm.TREADY),
    .tmds_tx_clk_p(tmds_tx_clk_p),
    .tmds_tx_clk_n(tmds_tx_clk_n),
    .tmds_tx_data_p(tmds_tx_data_p),
    .tmds_tx_data_n(tmds_tx_data_n),
    .aclk(aclk),
    .aresetn(aresetn),
    .hdmi_ref_clk(hdmi_ref_clk),
    .audio_pcm_clk(audio_pcm_clk)
  );

endmodule
