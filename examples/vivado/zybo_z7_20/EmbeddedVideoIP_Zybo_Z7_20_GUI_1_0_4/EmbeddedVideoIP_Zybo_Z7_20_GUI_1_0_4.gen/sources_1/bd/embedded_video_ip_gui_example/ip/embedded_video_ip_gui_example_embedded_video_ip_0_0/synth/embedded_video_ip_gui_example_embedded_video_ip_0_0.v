// (c) Copyright 1986-2022 Xilinx, Inc. All Rights Reserved.
// (c) Copyright 2022-2026 Advanced Micro Devices, Inc. All rights reserved.
// 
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


// IP VLNV: panfpga.org:video:embedded_video_ip:1.0
// IP Revision: 37

(* X_CORE_INFO = "embedded_video_ip_top,Vivado 2025.2.1" *)
(* CHECK_LICENSE_TYPE = "embedded_video_ip_gui_example_embedded_video_ip_0_0,embedded_video_ip_top,{}" *)
(* IP_DEFINITION_SOURCE = "package_project" *)
(* DowngradeIPIdentifiedWarnings = "yes" *)
module embedded_video_ip_gui_example_embedded_video_ip_0_0 (
  aclk,
  aresetn,
  hdmi_ref_clk,
  s_axis_hls_tdata,
  s_axis_hls_tvalid,
  s_axis_hls_tready,
  s_axis_hls_tuser,
  s_axis_hls_tlast,
  s_axis_vdma_tdata,
  s_axis_vdma_tvalid,
  s_axis_vdma_tready,
  s_axis_vdma_tuser,
  s_axis_vdma_tlast,
  bram_en,
  bram_addr,
  bram_dout,
  bram_busy,
  bram_frame_done,
  audio_pcm_clk,
  s_axis_audio_pcm_tdata,
  s_axis_audio_pcm_tvalid,
  s_axis_audio_pcm_tready,
  s_axi_awaddr,
  s_axi_awvalid,
  s_axi_awready,
  s_axi_wdata,
  s_axi_wstrb,
  s_axi_wvalid,
  s_axi_wready,
  s_axi_bresp,
  s_axi_bvalid,
  s_axi_bready,
  s_axi_araddr,
  s_axi_arvalid,
  s_axi_arready,
  s_axi_rdata,
  s_axi_rresp,
  s_axi_rvalid,
  s_axi_rready,
  tmds_tx_clk_p,
  tmds_tx_clk_n,
  tmds_tx_data_p,
  tmds_tx_data_n
);

(* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 aclk CLK" *)
(* X_INTERFACE_MODE = "slave" *)
(* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME aclk, ASSOCIATED_BUSIF S_AXI:S_AXIS_HLS:S_AXIS_VDMA, FREQ_HZ 100000000, ASSOCIATED_RESET aresetn, FREQ_TOLERANCE_HZ 0, PHASE 0.0, CLK_DOMAIN embedded_video_ip_gui_example_aclk, INSERT_VIP 0" *)
input wire aclk;
(* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 aresetn RST" *)
(* X_INTERFACE_MODE = "slave" *)
(* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME aresetn, POLARITY ACTIVE_LOW, INSERT_VIP 0" *)
input wire aresetn;
(* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 hdmi_ref_clk CLK" *)
(* X_INTERFACE_MODE = "slave" *)
(* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME hdmi_ref_clk, FREQ_HZ 50000000, FREQ_TOLERANCE_HZ 0, PHASE 0.0, CLK_DOMAIN embedded_video_ip_gui_example_hdmi_ref_clk, INSERT_VIP 0" *)
input wire hdmi_ref_clk;
(* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_hls TDATA" *)
(* X_INTERFACE_MODE = "slave" *)
(* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME s_axis_hls, TDATA_NUM_BYTES 4, TDEST_WIDTH 0, TID_WIDTH 0, TUSER_WIDTH 1, HAS_TREADY 1, HAS_TSTRB 0, HAS_TKEEP 0, HAS_TLAST 1, FREQ_HZ 100000000, PHASE 0.0, CLK_DOMAIN embedded_video_ip_gui_example_aclk, LAYERED_METADATA undef, INSERT_VIP 0" *)
input wire [31 : 0] s_axis_hls_tdata;
(* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_hls TVALID" *)
input wire s_axis_hls_tvalid;
(* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_hls TREADY" *)
output wire s_axis_hls_tready;
(* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_hls TUSER" *)
input wire s_axis_hls_tuser;
(* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_hls TLAST" *)
input wire s_axis_hls_tlast;
(* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_vdma TDATA" *)
(* X_INTERFACE_MODE = "slave" *)
(* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME s_axis_vdma, TDATA_NUM_BYTES 4, TDEST_WIDTH 0, TID_WIDTH 0, TUSER_WIDTH 1, HAS_TREADY 1, HAS_TSTRB 0, HAS_TKEEP 0, HAS_TLAST 1, FREQ_HZ 100000000, PHASE 0.0, CLK_DOMAIN embedded_video_ip_gui_example_aclk, LAYERED_METADATA undef, INSERT_VIP 0" *)
input wire [31 : 0] s_axis_vdma_tdata;
(* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_vdma TVALID" *)
input wire s_axis_vdma_tvalid;
(* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_vdma TREADY" *)
output wire s_axis_vdma_tready;
(* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_vdma TUSER" *)
input wire s_axis_vdma_tuser;
(* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_vdma TLAST" *)
input wire s_axis_vdma_tlast;
output wire bram_en;
output wire [17 : 0] bram_addr;
input wire [31 : 0] bram_dout;
output wire bram_busy;
output wire bram_frame_done;
(* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 audio_pcm_clk CLK" *)
(* X_INTERFACE_MODE = "slave" *)
(* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME audio_pcm_clk, FREQ_HZ 100000000, ASSOCIATED_BUSIF S_AXIS_AUDIO_PCM, FREQ_TOLERANCE_HZ 0, PHASE 0.0, CLK_DOMAIN embedded_video_ip_gui_example_audio_pcm_clk, INSERT_VIP 0" *)
input wire audio_pcm_clk;
(* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_audio_pcm TDATA" *)
(* X_INTERFACE_MODE = "slave" *)
(* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME s_axis_audio_pcm, TDATA_NUM_BYTES 6, TDEST_WIDTH 0, TID_WIDTH 0, TUSER_WIDTH 0, HAS_TREADY 1, HAS_TSTRB 0, HAS_TKEEP 0, HAS_TLAST 0, FREQ_HZ 100000000, PHASE 0.0, CLK_DOMAIN embedded_video_ip_gui_example_audio_pcm_clk, LAYERED_METADATA undef, INSERT_VIP 0" *)
input wire [47 : 0] s_axis_audio_pcm_tdata;
(* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_audio_pcm TVALID" *)
input wire s_axis_audio_pcm_tvalid;
(* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_audio_pcm TREADY" *)
output wire s_axis_audio_pcm_tready;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi AWADDR" *)
(* X_INTERFACE_MODE = "slave" *)
(* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME s_axi, DATA_WIDTH 32, PROTOCOL AXI4LITE, FREQ_HZ 100000000, ID_WIDTH 0, ADDR_WIDTH 6, AWUSER_WIDTH 0, ARUSER_WIDTH 0, WUSER_WIDTH 0, RUSER_WIDTH 0, BUSER_WIDTH 0, READ_WRITE_MODE READ_WRITE, HAS_BURST 0, HAS_LOCK 0, HAS_PROT 0, HAS_CACHE 0, HAS_QOS 0, HAS_REGION 0, HAS_WSTRB 1, HAS_BRESP 1, HAS_RRESP 1, SUPPORTS_NARROW_BURST 0, NUM_READ_OUTSTANDING 1, NUM_WRITE_OUTSTANDING 1, MAX_BURST_LENGTH 1, PHASE 0.0, CLK_DOMAIN embedded_video_ip_gui_example_aclk, NUM_READ_THREADS 1, NUM_W\
RITE_THREADS 1, RUSER_BITS_PER_BYTE 0, WUSER_BITS_PER_BYTE 0, INSERT_VIP 0" *)
input wire [5 : 0] s_axi_awaddr;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi AWVALID" *)
input wire s_axi_awvalid;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi AWREADY" *)
output wire s_axi_awready;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi WDATA" *)
input wire [31 : 0] s_axi_wdata;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi WSTRB" *)
input wire [3 : 0] s_axi_wstrb;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi WVALID" *)
input wire s_axi_wvalid;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi WREADY" *)
output wire s_axi_wready;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi BRESP" *)
output wire [1 : 0] s_axi_bresp;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi BVALID" *)
output wire s_axi_bvalid;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi BREADY" *)
input wire s_axi_bready;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi ARADDR" *)
input wire [5 : 0] s_axi_araddr;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi ARVALID" *)
input wire s_axi_arvalid;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi ARREADY" *)
output wire s_axi_arready;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi RDATA" *)
output wire [31 : 0] s_axi_rdata;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi RRESP" *)
output wire [1 : 0] s_axi_rresp;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi RVALID" *)
output wire s_axi_rvalid;
(* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi RREADY" *)
input wire s_axi_rready;
(* X_INTERFACE_INFO = "panfpga.org:interface:tmds:1.0 tmds_tx CLK_P" *)
(* X_INTERFACE_MODE = "master" *)
output wire tmds_tx_clk_p;
(* X_INTERFACE_INFO = "panfpga.org:interface:tmds:1.0 tmds_tx CLK_N" *)
output wire tmds_tx_clk_n;
(* X_INTERFACE_INFO = "panfpga.org:interface:tmds:1.0 tmds_tx DATA_P" *)
output wire [2 : 0] tmds_tx_data_p;
(* X_INTERFACE_INFO = "panfpga.org:interface:tmds:1.0 tmds_tx DATA_N" *)
output wire [2 : 0] tmds_tx_data_n;

  embedded_video_ip_top #(
    .MAX_INPUT_WIDTH(1280),
    .MAX_INPUT_HEIGHT(720),
    .BRAM_ADDR_WIDTH(18),
    .AXI_ADDR_WIDTH(6),
    .ENABLE_BRAM_SOURCE(1),
    .ENABLE_HLS_SOURCE(1),
    .ENABLE_VDMA_SOURCE(1),
    .SOURCE_SELECT_MODE(0),
    .FIXED_SOURCE(2),
    .FORMAT_SELECT_MODE(0),
    .FIXED_FORMAT(2),
    .MAX_SCALER_INPUT_WIDTH(1280),
    .MAX_SCALER_INPUT_HEIGHT(720),
    .ENABLE_SCALER(1),
    .LINE_BUFFER_IMPLEMENTATION(1),
    .ENABLE_HDMI_AUDIO(1),
    .AUDIO_SAMPLE_RATE_HZ(48000),
    .OUTPUT_COLOR_MODE(0),
    .COLORIMETRY(0),
    .YCC_RANGE(0),
    .OUTPUT_COLOR_DEPTH(8)
  ) inst (
    .aclk(aclk),
    .aresetn(aresetn),
    .hdmi_ref_clk(hdmi_ref_clk),
    .s_axis_hls_tdata(s_axis_hls_tdata),
    .s_axis_hls_tvalid(s_axis_hls_tvalid),
    .s_axis_hls_tready(s_axis_hls_tready),
    .s_axis_hls_tuser(s_axis_hls_tuser),
    .s_axis_hls_tlast(s_axis_hls_tlast),
    .s_axis_vdma_tdata(s_axis_vdma_tdata),
    .s_axis_vdma_tvalid(s_axis_vdma_tvalid),
    .s_axis_vdma_tready(s_axis_vdma_tready),
    .s_axis_vdma_tuser(s_axis_vdma_tuser),
    .s_axis_vdma_tlast(s_axis_vdma_tlast),
    .bram_en(bram_en),
    .bram_addr(bram_addr),
    .bram_dout(bram_dout),
    .bram_busy(bram_busy),
    .bram_frame_done(bram_frame_done),
    .audio_pcm_clk(audio_pcm_clk),
    .s_axis_audio_pcm_tdata(s_axis_audio_pcm_tdata),
    .s_axis_audio_pcm_tvalid(s_axis_audio_pcm_tvalid),
    .s_axis_audio_pcm_tready(s_axis_audio_pcm_tready),
    .s_axi_awaddr(s_axi_awaddr),
    .s_axi_awvalid(s_axi_awvalid),
    .s_axi_awready(s_axi_awready),
    .s_axi_wdata(s_axi_wdata),
    .s_axi_wstrb(s_axi_wstrb),
    .s_axi_wvalid(s_axi_wvalid),
    .s_axi_wready(s_axi_wready),
    .s_axi_bresp(s_axi_bresp),
    .s_axi_bvalid(s_axi_bvalid),
    .s_axi_bready(s_axi_bready),
    .s_axi_araddr(s_axi_araddr),
    .s_axi_arvalid(s_axi_arvalid),
    .s_axi_arready(s_axi_arready),
    .s_axi_rdata(s_axi_rdata),
    .s_axi_rresp(s_axi_rresp),
    .s_axi_rvalid(s_axi_rvalid),
    .s_axi_rready(s_axi_rready),
    .tmds_tx_clk_p(tmds_tx_clk_p),
    .tmds_tx_clk_n(tmds_tx_clk_n),
    .tmds_tx_data_p(tmds_tx_data_p),
    .tmds_tx_data_n(tmds_tx_data_n)
  );
endmodule
