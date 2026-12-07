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

// The following must be inserted into your Verilog file for this
// module to be instantiated. Change the instance name and port connections
// (in parentheses) to your own signal names.

// INST_TAG     ------ Begin cut for INSTANTIATION Template ------
embedded_video_ip_gui_example your_instance_name (
  .s_axi_awaddr(s_axi_awaddr), // input wire [5:0] s_axi_awaddr
  .s_axi_awvalid(s_axi_awvalid), // input wire s_axi_awvalid
  .s_axi_awready(s_axi_awready), // output wire s_axi_awready
  .s_axi_wdata(s_axi_wdata), // input wire [31:0] s_axi_wdata
  .s_axi_wstrb(s_axi_wstrb), // input wire [3:0] s_axi_wstrb
  .s_axi_wvalid(s_axi_wvalid), // input wire s_axi_wvalid
  .s_axi_wready(s_axi_wready), // output wire s_axi_wready
  .s_axi_bresp(s_axi_bresp), // output wire [1:0] s_axi_bresp
  .s_axi_bvalid(s_axi_bvalid), // output wire s_axi_bvalid
  .s_axi_bready(s_axi_bready), // input wire s_axi_bready
  .s_axi_araddr(s_axi_araddr), // input wire [5:0] s_axi_araddr
  .s_axi_arvalid(s_axi_arvalid), // input wire s_axi_arvalid
  .s_axi_arready(s_axi_arready), // output wire s_axi_arready
  .s_axi_rdata(s_axi_rdata), // output wire [31:0] s_axi_rdata
  .s_axi_rresp(s_axi_rresp), // output wire [1:0] s_axi_rresp
  .s_axi_rvalid(s_axi_rvalid), // output wire s_axi_rvalid
  .s_axi_rready(s_axi_rready), // input wire s_axi_rready
  .s_axis_vdma_tdata(s_axis_vdma_tdata), // input wire [31:0] s_axis_vdma_tdata
  .s_axis_vdma_tlast(s_axis_vdma_tlast), // input wire s_axis_vdma_tlast
  .s_axis_vdma_tuser(s_axis_vdma_tuser), // input wire s_axis_vdma_tuser
  .s_axis_vdma_tvalid(s_axis_vdma_tvalid), // input wire s_axis_vdma_tvalid
  .s_axis_vdma_tready(s_axis_vdma_tready), // output wire s_axis_vdma_tready
  .s_axis_hls_tdata(s_axis_hls_tdata), // input wire [31:0] s_axis_hls_tdata
  .s_axis_hls_tlast(s_axis_hls_tlast), // input wire s_axis_hls_tlast
  .s_axis_hls_tuser(s_axis_hls_tuser), // input wire s_axis_hls_tuser
  .s_axis_hls_tvalid(s_axis_hls_tvalid), // input wire s_axis_hls_tvalid
  .s_axis_hls_tready(s_axis_hls_tready), // output wire s_axis_hls_tready
  .s_axis_audio_pcm_tdata(s_axis_audio_pcm_tdata), // input wire [47:0] s_axis_audio_pcm_tdata
  .s_axis_audio_pcm_tvalid(s_axis_audio_pcm_tvalid), // input wire s_axis_audio_pcm_tvalid
  .s_axis_audio_pcm_tready(s_axis_audio_pcm_tready), // output wire s_axis_audio_pcm_tready
  .tmds_tx_clk_p(tmds_tx_clk_p), // output wire tmds_tx_clk_p
  .tmds_tx_clk_n(tmds_tx_clk_n), // output wire tmds_tx_clk_n
  .tmds_tx_data_p(tmds_tx_data_p), // output wire [2:0] tmds_tx_data_p
  .tmds_tx_data_n(tmds_tx_data_n), // output wire [2:0] tmds_tx_data_n
  .aclk(aclk), // input wire aclk
  .aresetn(aresetn), // input wire aresetn
  .hdmi_ref_clk(hdmi_ref_clk), // input wire hdmi_ref_clk
  .audio_pcm_clk(audio_pcm_clk), // input wire audio_pcm_clk
  .bram_en(bram_en), // output wire bram_en
  .bram_addr(bram_addr), // output wire [17:0] bram_addr
  .bram_dout(bram_dout), // input wire [31:0] bram_dout
  .bram_busy(bram_busy), // output wire bram_busy
  .bram_frame_done(bram_frame_done) // output wire bram_frame_done
);
// INST_TAG_END ------  End cut for INSTANTIATION Template  ------

// You must compile the wrapper file embedded_video_ip_gui_example.v when simulating
// the module, embedded_video_ip_gui_example. When compiling the wrapper file, be sure to
// reference the Verilog simulation library.
