//Copyright 1986-2022 Xilinx, Inc. All Rights Reserved.
//Copyright 2022-2026 Advanced Micro Devices, Inc. All Rights Reserved.
//--------------------------------------------------------------------------------
//Tool Version: Vivado v.2025.2.1 (lin64) Build 6403652 Thu Mar 19 13:47:00 MDT 2026
//Date        : Mon Dec  7 20:28:16 2026
//Host        : pzy-fpga running 64-bit Ubuntu 22.04.5 LTS
//Command     : generate_target embedded_video_ip_gui_example_wrapper.bd
//Design      : embedded_video_ip_gui_example_wrapper
//Purpose     : IP block netlist
//--------------------------------------------------------------------------------
`timescale 1 ps / 1 ps

module embedded_video_ip_gui_example_wrapper
   (aclk,
    aresetn,
    audio_pcm_clk,
    bram_addr,
    bram_busy,
    bram_dout,
    bram_en,
    bram_frame_done,
    hdmi_ref_clk,
    s_axi_araddr,
    s_axi_arready,
    s_axi_arvalid,
    s_axi_awaddr,
    s_axi_awready,
    s_axi_awvalid,
    s_axi_bready,
    s_axi_bresp,
    s_axi_bvalid,
    s_axi_rdata,
    s_axi_rready,
    s_axi_rresp,
    s_axi_rvalid,
    s_axi_wdata,
    s_axi_wready,
    s_axi_wstrb,
    s_axi_wvalid,
    s_axis_audio_pcm_tdata,
    s_axis_audio_pcm_tready,
    s_axis_audio_pcm_tvalid,
    s_axis_hls_tdata,
    s_axis_hls_tlast,
    s_axis_hls_tready,
    s_axis_hls_tuser,
    s_axis_hls_tvalid,
    s_axis_vdma_tdata,
    s_axis_vdma_tlast,
    s_axis_vdma_tready,
    s_axis_vdma_tuser,
    s_axis_vdma_tvalid,
    tmds_tx_clk_n,
    tmds_tx_clk_p,
    tmds_tx_data_n,
    tmds_tx_data_p);
  input aclk;
  input aresetn;
  input audio_pcm_clk;
  output [17:0]bram_addr;
  output bram_busy;
  input [31:0]bram_dout;
  output bram_en;
  output bram_frame_done;
  input hdmi_ref_clk;
  input [5:0]s_axi_araddr;
  output s_axi_arready;
  input s_axi_arvalid;
  input [5:0]s_axi_awaddr;
  output s_axi_awready;
  input s_axi_awvalid;
  input s_axi_bready;
  output [1:0]s_axi_bresp;
  output s_axi_bvalid;
  output [31:0]s_axi_rdata;
  input s_axi_rready;
  output [1:0]s_axi_rresp;
  output s_axi_rvalid;
  input [31:0]s_axi_wdata;
  output s_axi_wready;
  input [3:0]s_axi_wstrb;
  input s_axi_wvalid;
  input [47:0]s_axis_audio_pcm_tdata;
  output s_axis_audio_pcm_tready;
  input s_axis_audio_pcm_tvalid;
  input [31:0]s_axis_hls_tdata;
  input s_axis_hls_tlast;
  output s_axis_hls_tready;
  input s_axis_hls_tuser;
  input s_axis_hls_tvalid;
  input [31:0]s_axis_vdma_tdata;
  input s_axis_vdma_tlast;
  output s_axis_vdma_tready;
  input s_axis_vdma_tuser;
  input s_axis_vdma_tvalid;
  output tmds_tx_clk_n;
  output tmds_tx_clk_p;
  output [2:0]tmds_tx_data_n;
  output [2:0]tmds_tx_data_p;

  wire aclk;
  wire aresetn;
  wire audio_pcm_clk;
  wire [17:0]bram_addr;
  wire bram_busy;
  wire [31:0]bram_dout;
  wire bram_en;
  wire bram_frame_done;
  wire hdmi_ref_clk;
  wire [5:0]s_axi_araddr;
  wire s_axi_arready;
  wire s_axi_arvalid;
  wire [5:0]s_axi_awaddr;
  wire s_axi_awready;
  wire s_axi_awvalid;
  wire s_axi_bready;
  wire [1:0]s_axi_bresp;
  wire s_axi_bvalid;
  wire [31:0]s_axi_rdata;
  wire s_axi_rready;
  wire [1:0]s_axi_rresp;
  wire s_axi_rvalid;
  wire [31:0]s_axi_wdata;
  wire s_axi_wready;
  wire [3:0]s_axi_wstrb;
  wire s_axi_wvalid;
  wire [47:0]s_axis_audio_pcm_tdata;
  wire s_axis_audio_pcm_tready;
  wire s_axis_audio_pcm_tvalid;
  wire [31:0]s_axis_hls_tdata;
  wire s_axis_hls_tlast;
  wire s_axis_hls_tready;
  wire s_axis_hls_tuser;
  wire s_axis_hls_tvalid;
  wire [31:0]s_axis_vdma_tdata;
  wire s_axis_vdma_tlast;
  wire s_axis_vdma_tready;
  wire s_axis_vdma_tuser;
  wire s_axis_vdma_tvalid;
  wire tmds_tx_clk_n;
  wire tmds_tx_clk_p;
  wire [2:0]tmds_tx_data_n;
  wire [2:0]tmds_tx_data_p;

  embedded_video_ip_gui_example embedded_video_ip_gui_example_i
       (.aclk(aclk),
        .aresetn(aresetn),
        .audio_pcm_clk(audio_pcm_clk),
        .bram_addr(bram_addr),
        .bram_busy(bram_busy),
        .bram_dout(bram_dout),
        .bram_en(bram_en),
        .bram_frame_done(bram_frame_done),
        .hdmi_ref_clk(hdmi_ref_clk),
        .s_axi_araddr(s_axi_araddr),
        .s_axi_arready(s_axi_arready),
        .s_axi_arvalid(s_axi_arvalid),
        .s_axi_awaddr(s_axi_awaddr),
        .s_axi_awready(s_axi_awready),
        .s_axi_awvalid(s_axi_awvalid),
        .s_axi_bready(s_axi_bready),
        .s_axi_bresp(s_axi_bresp),
        .s_axi_bvalid(s_axi_bvalid),
        .s_axi_rdata(s_axi_rdata),
        .s_axi_rready(s_axi_rready),
        .s_axi_rresp(s_axi_rresp),
        .s_axi_rvalid(s_axi_rvalid),
        .s_axi_wdata(s_axi_wdata),
        .s_axi_wready(s_axi_wready),
        .s_axi_wstrb(s_axi_wstrb),
        .s_axi_wvalid(s_axi_wvalid),
        .s_axis_audio_pcm_tdata(s_axis_audio_pcm_tdata),
        .s_axis_audio_pcm_tready(s_axis_audio_pcm_tready),
        .s_axis_audio_pcm_tvalid(s_axis_audio_pcm_tvalid),
        .s_axis_hls_tdata(s_axis_hls_tdata),
        .s_axis_hls_tlast(s_axis_hls_tlast),
        .s_axis_hls_tready(s_axis_hls_tready),
        .s_axis_hls_tuser(s_axis_hls_tuser),
        .s_axis_hls_tvalid(s_axis_hls_tvalid),
        .s_axis_vdma_tdata(s_axis_vdma_tdata),
        .s_axis_vdma_tlast(s_axis_vdma_tlast),
        .s_axis_vdma_tready(s_axis_vdma_tready),
        .s_axis_vdma_tuser(s_axis_vdma_tuser),
        .s_axis_vdma_tvalid(s_axis_vdma_tvalid),
        .tmds_tx_clk_n(tmds_tx_clk_n),
        .tmds_tx_clk_p(tmds_tx_clk_p),
        .tmds_tx_data_n(tmds_tx_data_n),
        .tmds_tx_data_p(tmds_tx_data_p));
endmodule
