`timescale 1ns/1ps
module tb_embedded_video_ip_axis_core;
  logic aclk = 1'b0;
  logic aresetn = 1'b0;
  always #5 aclk = ~aclk;

  logic [23:0] s_axis_video_tdata;
  logic s_axis_video_tvalid, s_axis_video_tready;
  logic s_axis_video_tuser, s_axis_video_tlast;
  logic [23:0] m_axis_video_tdata;
  logic m_axis_video_tvalid, m_axis_video_tready;
  logic m_axis_video_tuser, m_axis_video_tlast;

  logic [5:0] s_axi_awaddr, s_axi_araddr;
  logic s_axi_awvalid, s_axi_awready;
  logic [31:0] s_axi_wdata;
  logic [3:0] s_axi_wstrb;
  logic s_axi_wvalid, s_axi_wready;
  logic [1:0] s_axi_bresp;
  logic s_axi_bvalid, s_axi_bready;
  logic s_axi_arvalid, s_axi_arready;
  logic [31:0] s_axi_rdata;
  logic [1:0] s_axi_rresp;
  logic s_axi_rvalid, s_axi_rready;
  logic hdmi_audio_enable, hdmi_link_mode, output_color_ycbcr, audio_mute;
  logic [16:0] audio_gain_q15;
  logic [3:0] video_mode_request;
  logic video_mode_commit, video_mode_error_clear;
  logic video_mode_config_ready;
  logic [31:0] frame_count, frame_error_flags;
  integer output_beats = 0;
  integer commit_count = 0;

  embedded_video_ip_axis_core #(
    .AXI_ADDR_WIDTH(6),
    .MAX_INPUT_WIDTH(1920),
    .MAX_INPUT_HEIGHT(1080),
    .OUTPUT_MODE_MASK(9'h1ff),
    .DVI_ONLY(1'b0),
    .ENABLE_HDMI_AUDIO(1'b1)
  ) dut (
    .aclk(aclk), .aresetn(aresetn),
    .s_axis_video_tdata(s_axis_video_tdata),
    .s_axis_video_tvalid(s_axis_video_tvalid),
    .s_axis_video_tready(s_axis_video_tready),
    .s_axis_video_tuser(s_axis_video_tuser),
    .s_axis_video_tlast(s_axis_video_tlast),
    .m_axis_video_tdata(m_axis_video_tdata),
    .m_axis_video_tvalid(m_axis_video_tvalid),
    .m_axis_video_tready(m_axis_video_tready),
    .m_axis_video_tuser(m_axis_video_tuser),
    .m_axis_video_tlast(m_axis_video_tlast),
    .s_axi_awaddr(s_axi_awaddr), .s_axi_awvalid(s_axi_awvalid),
    .s_axi_awready(s_axi_awready), .s_axi_wdata(s_axi_wdata),
    .s_axi_wstrb(s_axi_wstrb), .s_axi_wvalid(s_axi_wvalid),
    .s_axi_wready(s_axi_wready), .s_axi_bresp(s_axi_bresp),
    .s_axi_bvalid(s_axi_bvalid), .s_axi_bready(s_axi_bready),
    .s_axi_araddr(s_axi_araddr), .s_axi_arvalid(s_axi_arvalid),
    .s_axi_arready(s_axi_arready), .s_axi_rdata(s_axi_rdata),
    .s_axi_rresp(s_axi_rresp), .s_axi_rvalid(s_axi_rvalid),
    .s_axi_rready(s_axi_rready),
    .hdmi_audio_enable(hdmi_audio_enable), .hdmi_link_mode(hdmi_link_mode),
    .output_color_ycbcr(output_color_ycbcr), .audio_mute(audio_mute),
    .audio_gain_q15(audio_gain_q15),
    .audio_underflow(1'b0), .audio_overflow(1'b0),
    .hdmi_diag_status(6'd0), .phy_errors(2'd0),
    .video_mode_request(video_mode_request),
    .video_mode_commit(video_mode_commit),
    .video_mode_error_clear(video_mode_error_clear),
    .video_mode_active(4'd0), .video_mode_busy(1'b0),
    .video_mode_error(1'b0), .video_mode_debug_state(3'd0),
    .video_mode_failure_stage(3'd0),
    .video_mode_config_ready(video_mode_config_ready),
    .video_mode_vsync_level(1'b0),
    .frame_count(frame_count), .frame_error_flags(frame_error_flags)
  );

  always @(posedge aclk) begin
    if (aresetn && m_axis_video_tvalid && m_axis_video_tready)
      output_beats <= output_beats + 1;
    if (aresetn && video_mode_commit)
      commit_count <= commit_count + 1;
  end

  task automatic axi_write(
    input logic [5:0] address,
    input logic [31:0] value,
    input logic [1:0] expected_response
  );
    begin
      @(negedge aclk);
      s_axi_awaddr = address;
      s_axi_wdata = value;
      s_axi_wstrb = 4'hf;
      s_axi_awvalid = 1'b1;
      s_axi_wvalid = 1'b1;
      wait (s_axi_awready && s_axi_wready);
      @(posedge aclk);
      @(negedge aclk);
      s_axi_awvalid = 1'b0;
      s_axi_wvalid = 1'b0;
      wait (s_axi_bvalid);
      if (s_axi_bresp !== expected_response)
        $fatal(1, "AXI write response mismatch at %h: got %b expected %b",
               address, s_axi_bresp, expected_response);
      s_axi_bready = 1'b1;
      @(posedge aclk);
      @(negedge aclk);
      s_axi_bready = 1'b0;
    end
  endtask

  task automatic axi_read(input logic [5:0] address, output logic [31:0] value);
    begin
      @(negedge aclk);
      s_axi_araddr = address;
      s_axi_arvalid = 1'b1;
      wait (s_axi_arready);
      @(posedge aclk);
      @(negedge aclk);
      s_axi_arvalid = 1'b0;
      wait (s_axi_rvalid);
      value = s_axi_rdata;
      s_axi_rready = 1'b1;
      @(posedge aclk);
      @(negedge aclk);
      s_axi_rready = 1'b0;
    end
  endtask

  task automatic send_pixel(
    input logic [23:0] pixel,
    input logic sof,
    input logic eol,
    input logic stall_once
  );
    begin
      @(negedge aclk);
      s_axis_video_tdata = pixel;
      s_axis_video_tuser = sof;
      s_axis_video_tlast = eol;
      s_axis_video_tvalid = 1'b1;
      m_axis_video_tready = !stall_once;
      @(posedge aclk);
      if (stall_once) begin
        if (s_axis_video_tready !== 1'b0 ||
            m_axis_video_tvalid !== 1'b1 ||
            m_axis_video_tdata !== pixel ||
            m_axis_video_tuser !== sof ||
            m_axis_video_tlast !== eol)
          $fatal(1, "Output payload or backpressure changed while stalled");
        @(negedge aclk);
        m_axis_video_tready = 1'b1;
        @(posedge aclk);
      end
      if (s_axis_video_tready !== 1'b1 ||
          m_axis_video_tvalid !== 1'b1 ||
          m_axis_video_tdata !== pixel ||
          m_axis_video_tuser !== sof ||
          m_axis_video_tlast !== eol)
        $fatal(1, "AXI Video pass-through mismatch");
      @(negedge aclk);
      s_axis_video_tvalid = 1'b0;
      m_axis_video_tready = 1'b0;
    end
  endtask

  task automatic configure_mode(
    input logic [3:0] mode,
    input logic [15:0] width,
    input logic [15:0] height,
    input logic link_hdmi,
    input logic ycbcr
  );
    logic [31:0] control;
    begin
      axi_write(6'h04, {height, width}, 2'b00);
      control = 32'h00000081 | ({28'd0, mode} << 9);
      if (link_hdmi) control |= 32'h08;
      if (ycbcr) control |= 32'h10;
      axi_write(6'h00, control, 2'b00);
      if (video_mode_request !== mode || !video_mode_config_ready)
        $fatal(1, "Mode %0d was not committed", mode);
    end
  endtask

  logic [31:0] readback;
  logic [23:0] pixel;
  integer commits_before_same_vic;
  integer mode_index;
  integer x, y;
  initial begin
    s_axis_video_tdata = 0;
    s_axis_video_tvalid = 0;
    s_axis_video_tuser = 0;
    s_axis_video_tlast = 0;
    m_axis_video_tready = 0;
    s_axi_awaddr = 0;
    s_axi_awvalid = 0;
    s_axi_wdata = 0;
    s_axi_wstrb = 0;
    s_axi_wvalid = 0;
    s_axi_bready = 0;
    s_axi_araddr = 0;
    s_axi_arvalid = 0;
    s_axi_rready = 0;

    repeat (4) @(posedge aclk);
    @(negedge aclk);
    aresetn = 1'b1;
    repeat (2) @(posedge aclk);

    if (!video_mode_config_ready || audio_gain_q15 != 17'd32768)
      $fatal(1, "Reset defaults are incorrect");

    configure_mode(2'd0, 16'd640, 16'd480, 1'b0, 1'b0);
    configure_mode(2'd1, 16'd1280, 16'd720, 1'b1, 1'b0);
    configure_mode(2'd2, 16'd1920, 16'd1080, 1'b1, 1'b1);
    configure_mode(2'd3, 16'd1920, 16'd1080, 1'b1, 1'b0);

    /* A mode commit with the wrong input size must fail and leave the VIC intact. */
    axi_write(6'h04, {16'd640, 16'd480}, 2'b00);
    if (video_mode_config_ready)
      $fatal(1, "Mismatched input dimensions were reported ready");
    axi_write(6'h00, 32'h00000281, 2'b10);
    if (video_mode_request !== 2'd3)
      $fatal(1, "Rejected mode transaction changed the active request");

    configure_mode(2'd0, 16'd640, 16'd480, 1'b0, 1'b0);

    /* Verify that a stalled 24-bit RBG pixel and its SOF/EOL sidebands hold. */
    send_pixel(24'h12_34_56, 1'b1, 1'b0, 1'b1);
    if (output_beats != 1)
      $fatal(1, "Stalled first pixel was dropped or duplicated");

    /* Complete one exact 640x480p60 frame with periodic sink backpressure. */
    for (y = 0; y < 480; y = y + 1) begin
      for (x = 0; x < 640; x = x + 1) begin
        pixel[23:16] = x[7:0];
        pixel[15:8] = y[7:0];
        pixel[7:0] = (x ^ y) & 8'hff;
        if (!(x == 0 && y == 0))
          send_pixel(pixel, (x == 0 && y == 0), (x == 639),
                     ((x + y) % 23 == 0));
      end
    end
    send_pixel(24'h01_02_03, 1'b1, 1'b0, 1'b0);
    repeat (2) @(posedge aclk);
    axi_read(6'h0c, readback);
    if (readback != 2)
      $fatal(1, "SOF counter did not count accepted frames: %0d", readback);
    axi_read(6'h10, readback);
    if (readback != 0)
      $fatal(1, "Correct 640x480 frame raised size errors: %h", readback);
    axi_read(6'h08, readback);
    if (readback[28:25] != 0 || readback[5] != 1'b1 ||
        readback[10] != 1'b0 || readback[11] != 1'b0 ||
        readback[21] != 1'b1 || readback[24:22] != 3'd2)
      $fatal(1, "Status capability/link fields are incorrect: %h", readback);
    axi_read(6'h1c, readback);
    if (readback !== 32'h1ff) $fatal(1,"Mode mask mismatch");
    if (output_beats != (640*480 + 1))
      $fatal(1, "Expected %0d accepted output pixels, observed %0d",
             (640*480 + 1), output_beats);
    commits_before_same_vic = commit_count;
    configure_mode(2'd0, 16'd640, 16'd480, 1'b1, 1'b1);
    if (commit_count != commits_before_same_vic ||
        !hdmi_link_mode || !output_color_ycbcr)
      $fatal(1, "Same-VIC link/color commit incorrectly retriggered timing or failed to apply");
    if (commit_count != 4)
      $fatal(1, "Expected four VIC-changing mode commits, observed %0d", commit_count);
    // 补全已经开始的 480p 帧，随后在帧间切换到 720p。
    for (y = 0; y < 480; y = y + 1) begin
      for (x = 0; x < 640; x = x + 1) begin
        if (!(x == 0 && y == 0))
          send_pixel(24'h12_34_56, 1'b0, (x == 639), 1'b0);
      end
    end
    configure_mode(2'd1, 16'd1280, 16'd720, 1'b1, 1'b0);
    send_pixel(24'h01_02_03, 1'b1, 1'b0, 1'b0);
    axi_read(6'h10, readback);
    if (readback != 0)
      $fatal(1, "Complete 480p frame was rejected after switching to 720p: %h", readback);

    // 新帧的一行长度正确，但提前收到下一帧 SOF，必须报告高度错误。
    for (x = 1; x < 1280; x = x + 1)
      send_pixel(24'h12_34_56, 1'b0, (x == 1279), 1'b0);
    send_pixel(24'h01_02_03, 1'b1, 1'b0, 1'b0);
    axi_read(6'h10, readback);
    if (readback != 32'h00000002)
      $fatal(1, "Truncated 720p frame did not raise only a height error: %h", readback);
    $display("TEST_PASS: tb_embedded_video_ip_axis_core modes=4 frame=640x480 backpressure=1 mode_switch=1");
    $finish;
  end

  initial begin
    #100000000;
    $fatal(1, "Timeout");
  end
endmodule
