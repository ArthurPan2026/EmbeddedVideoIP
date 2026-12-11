`timescale 1ns/1ps
// 形式化证明：AXI-Lite 非法写返回 SLVERR 且零副作用、DVI_ONLY 硬件强制
module embedded_video_ip_axis_core_formal (
  input logic        aclk,
  input logic        aresetn,
  input logic [23:0] s_axis_video_tdata,
  input logic        s_axis_video_tvalid,
  input logic        s_axis_video_tuser,
  input logic        s_axis_video_tlast,
  input logic        m_axis_video_tready,
  input logic [5:0]  s_axi_awaddr,
  input logic        s_axi_awvalid,
  input logic [31:0] s_axi_wdata,
  input logic [3:0]  s_axi_wstrb,
  input logic        s_axi_wvalid,
  input logic        s_axi_bready,
  input logic [5:0]  s_axi_araddr,
  input logic        s_axi_arvalid,
  input logic        s_axi_rready
);
  logic s_tready, m_tvalid, m_tuser, m_tlast;
  logic [23:0] m_tdata;
  logic awready, wready, bvalid, arready, rvalid;
  logic [1:0] bresp, rresp, vmode_req;
  logic [31:0] rdata, fcnt, ferr;
  logic hdmi_aud_en, hdmi_link, ycbcr, amute, vcommit, verr_clr, vcfg_rdy;
  logic [16:0] again;

  embedded_video_ip_axis_core #(
    .AXI_ADDR_WIDTH(6), .MAX_INPUT_WIDTH(1920), .MAX_INPUT_HEIGHT(1080),
    .OUTPUT_MODE_MASK(4'b1111), .DVI_ONLY(1'b0), .ENABLE_HDMI_AUDIO(1'b1),
    .AUDIO_SAMPLE_RATE_HZ(48000)
  ) u_hdmi (
    .aclk(aclk), .aresetn(aresetn),
    .s_axis_video_tdata(s_axis_video_tdata), .s_axis_video_tvalid(s_axis_video_tvalid),
    .s_axis_video_tready(s_tready), .s_axis_video_tuser(s_axis_video_tuser),
    .s_axis_video_tlast(s_axis_video_tlast),
    .m_axis_video_tdata(m_tdata), .m_axis_video_tvalid(m_tvalid),
    .m_axis_video_tready(m_axis_video_tready), .m_axis_video_tuser(m_tuser),
    .m_axis_video_tlast(m_tlast),
    .s_axi_awaddr(s_axi_awaddr), .s_axi_awvalid(s_axi_awvalid), .s_axi_awready(awready),
    .s_axi_wdata(s_axi_wdata), .s_axi_wstrb(s_axi_wstrb), .s_axi_wvalid(s_axi_wvalid),
    .s_axi_wready(wready), .s_axi_bresp(bresp), .s_axi_bvalid(bvalid), .s_axi_bready(s_axi_bready),
    .s_axi_araddr(s_axi_araddr), .s_axi_arvalid(s_axi_arvalid), .s_axi_arready(arready),
    .s_axi_rdata(rdata), .s_axi_rresp(rresp), .s_axi_rvalid(rvalid), .s_axi_rready(s_axi_rready),
    .hdmi_audio_enable(hdmi_aud_en), .hdmi_link_mode(hdmi_link),
    .output_color_ycbcr(ycbcr), .audio_mute(amute), .audio_gain_q15(again),
    .audio_underflow(1'b0), .audio_overflow(1'b0), .hdmi_diag_status(6'd0),
    .phy_errors(2'd0), .video_mode_request(vmode_req), .video_mode_commit(vcommit),
    .video_mode_error_clear(verr_clr), .video_mode_active(2'd0), .video_mode_busy(1'b0),
    .video_mode_error(1'b0), .video_mode_debug_state(3'd0), .video_mode_failure_stage(3'd0),
    .video_mode_config_ready(vcfg_rdy), .video_mode_vsync_level(1'b0),
    .frame_count(fcnt), .frame_error_flags(ferr)
  );

  logic dvi_aud_en, dvi_link, dvi_ycbcr;
  embedded_video_ip_axis_core #(
    .AXI_ADDR_WIDTH(6), .MAX_INPUT_WIDTH(640), .MAX_INPUT_HEIGHT(480),
    .OUTPUT_MODE_MASK(4'b0001), .DVI_ONLY(1'b1), .ENABLE_HDMI_AUDIO(1'b0),
    .AUDIO_SAMPLE_RATE_HZ(48000)
  ) u_dvi (
    .aclk(aclk), .aresetn(aresetn),
    .s_axis_video_tdata(s_axis_video_tdata), .s_axis_video_tvalid(s_axis_video_tvalid),
    .s_axis_video_tready(), .s_axis_video_tuser(s_axis_video_tuser),
    .s_axis_video_tlast(s_axis_video_tlast),
    .m_axis_video_tdata(), .m_axis_video_tvalid(), .m_axis_video_tready(m_axis_video_tready),
    .m_axis_video_tuser(), .m_axis_video_tlast(),
    .s_axi_awaddr(s_axi_awaddr), .s_axi_awvalid(s_axi_awvalid), .s_axi_awready(),
    .s_axi_wdata(s_axi_wdata), .s_axi_wstrb(s_axi_wstrb), .s_axi_wvalid(s_axi_wvalid),
    .s_axi_wready(), .s_axi_bresp(), .s_axi_bvalid(), .s_axi_bready(s_axi_bready),
    .s_axi_araddr(s_axi_araddr), .s_axi_arvalid(s_axi_arvalid), .s_axi_arready(),
    .s_axi_rdata(), .s_axi_rresp(), .s_axi_rvalid(), .s_axi_rready(s_axi_rready),
    .hdmi_audio_enable(dvi_aud_en), .hdmi_link_mode(dvi_link),
    .output_color_ycbcr(dvi_ycbcr), .audio_mute(), .audio_gain_q15(),
    .audio_underflow(1'b0), .audio_overflow(1'b0), .hdmi_diag_status(6'd0),
    .phy_errors(2'd0), .video_mode_request(), .video_mode_commit(),
    .video_mode_error_clear(), .video_mode_active(2'd0), .video_mode_busy(1'b0),
    .video_mode_error(1'b0), .video_mode_debug_state(3'd0), .video_mode_failure_stage(3'd0),
    .video_mode_config_ready(), .video_mode_vsync_level(1'b0),
    .frame_count(), .frame_error_flags()
  );

  logic past_valid = 1'b0;
  always_ff @(posedge aclk) begin
    past_valid <= 1'b1;
    if (!past_valid)
      assume (!aresetn);
    else
      assume (aresetn);
  end

  always_ff @(posedge aclk) begin
    if (past_valid && aresetn) begin
      // DVI_ONLY 硬件强制锁死（CTS 7-33）
      assert (!dvi_link && !dvi_ycbcr && !dvi_aud_en);
      // 非 HDMI 链路下绝不允许音频与 YCbCr
      if (!hdmi_link) begin
        assert (!hdmi_aud_en);
        assert (!ycbcr);
      end
      // 返回 SLVERR(2'b10) 的新写响应周期，绝不能改变任何配置输出或触发 commit/error_clear
      if (bvalid && !$past(bvalid) && (bresp == 2'b10)) begin
        assert (hdmi_link == $past(hdmi_link));
        assert (ycbcr == $past(ycbcr));
        assert (hdmi_aud_en == $past(hdmi_aud_en));
        assert (amute == $past(amute));
        assert (again == $past(again));
        assert (vmode_req == $past(vmode_req));
        assert (!vcommit);
        assert (!verr_clr);
      end
      // 当 config 未就绪时绝不传递有效流
      if (!vcfg_rdy) begin
        assert (!m_tvalid);
        assert (!s_tready);
      end

      cover (bvalid && bresp == 2'b10);
      cover (vcommit && hdmi_link && hdmi_aud_en);
    end
  end
endmodule
