//Copyright 1986-2022 Xilinx, Inc. All Rights Reserved.
//Copyright 2022-2026 Advanced Micro Devices, Inc. All Rights Reserved.
//--------------------------------------------------------------------------------
//Tool Version: Vivado v.2025.2.1 (lin64) Build 6403652 Thu Mar 19 13:47:00 MDT 2026
//Date        : Mon Dec  7 20:28:16 2026
//Host        : pzy-fpga running 64-bit Ubuntu 22.04.5 LTS
//Command     : generate_target embedded_video_ip_gui_example.bd
//Design      : embedded_video_ip_gui_example
//Purpose     : IP block netlist
//--------------------------------------------------------------------------------
`timescale 1 ps / 1 ps

(* CORE_GENERATION_INFO = "embedded_video_ip_gui_example,IP_Integrator,{x_ipVendor=xilinx.com,x_ipLibrary=BlockDiagram,x_ipName=embedded_video_ip_gui_example,x_ipVersion=1.00.a,x_ipLanguage=VERILOG,numBlks=1,numReposBlks=1,numNonXlnxBlks=1,numHierBlks=0,maxHierDepth=0,numSysgenBlks=0,numHlsBlks=0,numHdlrefBlks=0,numPkgbdBlks=0,bdsource=USER,synth_mode=Hierarchical}" *) (* HW_HANDOFF = "embedded_video_ip_gui_example.hwdef" *) 
module embedded_video_ip_gui_example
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
  (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 CLK.ACLK CLK" *) (* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME CLK.ACLK, ASSOCIATED_BUSIF s_axi:s_axis_vdma:s_axis_hls, ASSOCIATED_RESET aresetn, CLK_DOMAIN embedded_video_ip_gui_example_aclk, FREQ_HZ 100000000, FREQ_TOLERANCE_HZ 0, INSERT_VIP 0, PHASE 0.0" *) input aclk;
  (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 RST.ARESETN RST" *) (* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME RST.ARESETN, INSERT_VIP 0, POLARITY ACTIVE_LOW" *) input aresetn;
  (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 CLK.AUDIO_PCM_CLK CLK" *) (* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME CLK.AUDIO_PCM_CLK, ASSOCIATED_BUSIF s_axis_audio_pcm, CLK_DOMAIN embedded_video_ip_gui_example_audio_pcm_clk, FREQ_HZ 100000000, FREQ_TOLERANCE_HZ 0, INSERT_VIP 0, PHASE 0.0" *) input audio_pcm_clk;
  output [17:0]bram_addr;
  output bram_busy;
  input [31:0]bram_dout;
  output bram_en;
  output bram_frame_done;
  (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 CLK.HDMI_REF_CLK CLK" *) (* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME CLK.HDMI_REF_CLK, CLK_DOMAIN embedded_video_ip_gui_example_hdmi_ref_clk, FREQ_HZ 50000000, FREQ_TOLERANCE_HZ 0, INSERT_VIP 0, PHASE 0.0" *) input hdmi_ref_clk;
  (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi ARADDR" *) (* X_INTERFACE_MODE = "Slave" *) (* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME s_axi, ADDR_WIDTH 6, ARUSER_WIDTH 0, AWUSER_WIDTH 0, BUSER_WIDTH 0, CLK_DOMAIN embedded_video_ip_gui_example_aclk, DATA_WIDTH 32, FREQ_HZ 100000000, HAS_BRESP 1, HAS_BURST 0, HAS_CACHE 0, HAS_LOCK 0, HAS_PROT 0, HAS_QOS 0, HAS_REGION 0, HAS_RRESP 1, HAS_WSTRB 1, ID_WIDTH 0, INSERT_VIP 0, MAX_BURST_LENGTH 1, NUM_READ_OUTSTANDING 1, NUM_READ_THREADS 1, NUM_WRITE_OUTSTANDING 1, NUM_WRITE_THREADS 1, PHASE 0.0, PROTOCOL AXI4LITE, READ_WRITE_MODE READ_WRITE, RUSER_BITS_PER_BYTE 0, RUSER_WIDTH 0, SUPPORTS_NARROW_BURST 0, WUSER_BITS_PER_BYTE 0, WUSER_WIDTH 0" *) input [5:0]s_axi_araddr;
  (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi ARREADY" *) output s_axi_arready;
  (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi ARVALID" *) input s_axi_arvalid;
  (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi AWADDR" *) input [5:0]s_axi_awaddr;
  (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi AWREADY" *) output s_axi_awready;
  (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi AWVALID" *) input s_axi_awvalid;
  (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi BREADY" *) input s_axi_bready;
  (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi BRESP" *) output [1:0]s_axi_bresp;
  (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi BVALID" *) output s_axi_bvalid;
  (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi RDATA" *) output [31:0]s_axi_rdata;
  (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi RREADY" *) input s_axi_rready;
  (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi RRESP" *) output [1:0]s_axi_rresp;
  (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi RVALID" *) output s_axi_rvalid;
  (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi WDATA" *) input [31:0]s_axi_wdata;
  (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi WREADY" *) output s_axi_wready;
  (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi WSTRB" *) input [3:0]s_axi_wstrb;
  (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi WVALID" *) input s_axi_wvalid;
  (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_audio_pcm TDATA" *) (* X_INTERFACE_MODE = "Slave" *) (* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME s_axis_audio_pcm, CLK_DOMAIN embedded_video_ip_gui_example_audio_pcm_clk, FREQ_HZ 100000000, HAS_TKEEP 0, HAS_TLAST 0, HAS_TREADY 1, HAS_TSTRB 0, INSERT_VIP 0, LAYERED_METADATA undef, PHASE 0.0, TDATA_NUM_BYTES 6, TDEST_WIDTH 0, TID_WIDTH 0, TUSER_WIDTH 0" *) input [47:0]s_axis_audio_pcm_tdata;
  (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_audio_pcm TREADY" *) output s_axis_audio_pcm_tready;
  (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_audio_pcm TVALID" *) input s_axis_audio_pcm_tvalid;
  (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_hls TDATA" *) (* X_INTERFACE_MODE = "Slave" *) (* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME s_axis_hls, CLK_DOMAIN embedded_video_ip_gui_example_aclk, FREQ_HZ 100000000, HAS_TKEEP 0, HAS_TLAST 1, HAS_TREADY 1, HAS_TSTRB 0, INSERT_VIP 0, LAYERED_METADATA undef, PHASE 0.0, TDATA_NUM_BYTES 4, TDEST_WIDTH 0, TID_WIDTH 0, TUSER_WIDTH 1" *) input [31:0]s_axis_hls_tdata;
  (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_hls TLAST" *) input s_axis_hls_tlast;
  (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_hls TREADY" *) output s_axis_hls_tready;
  (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_hls TUSER" *) input s_axis_hls_tuser;
  (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_hls TVALID" *) input s_axis_hls_tvalid;
  (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_vdma TDATA" *) (* X_INTERFACE_MODE = "Slave" *) (* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME s_axis_vdma, CLK_DOMAIN embedded_video_ip_gui_example_aclk, FREQ_HZ 100000000, HAS_TKEEP 0, HAS_TLAST 1, HAS_TREADY 1, HAS_TSTRB 0, INSERT_VIP 0, LAYERED_METADATA undef, PHASE 0.0, TDATA_NUM_BYTES 4, TDEST_WIDTH 0, TID_WIDTH 0, TUSER_WIDTH 1" *) input [31:0]s_axis_vdma_tdata;
  (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_vdma TLAST" *) input s_axis_vdma_tlast;
  (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_vdma TREADY" *) output s_axis_vdma_tready;
  (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_vdma TUSER" *) input s_axis_vdma_tuser;
  (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_vdma TVALID" *) input s_axis_vdma_tvalid;
  (* X_INTERFACE_INFO = "panfpga.org:interface:tmds:1.0 tmds_tx CLK_N" *) (* X_INTERFACE_MODE = "Master" *) output tmds_tx_clk_n;
  (* X_INTERFACE_INFO = "panfpga.org:interface:tmds:1.0 tmds_tx CLK_P" *) output tmds_tx_clk_p;
  (* X_INTERFACE_INFO = "panfpga.org:interface:tmds:1.0 tmds_tx DATA_N" *) output [2:0]tmds_tx_data_n;
  (* X_INTERFACE_INFO = "panfpga.org:interface:tmds:1.0 tmds_tx DATA_P" *) output [2:0]tmds_tx_data_p;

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

  embedded_video_ip_gui_example_embedded_video_ip_0_0 embedded_video_ip_0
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
