`timescale 1ns/1ps
// 形式化证明：DVI 模式下绝不产生 HDMI 专有符号（CTS 7-33），以及视频/控制基本不变量（CTS 7-17）
module hdmi_line_slot_scheduler_formal (
  input logic pixel_clk,
  input logic aresetn,
  input logic hdmi_mode_request,
  input logic packet_active,
  input logic video_de_lookahead,
  input logic hsync_delayed,
  input logic packet_loaded,
  input logic packet_offer,
  input logic packet_cancel
);
  localparam logic [2:0] MODE_CONTROL        = 3'd0;
  localparam logic [2:0] MODE_VIDEO          = 3'd1;
  localparam logic [2:0] MODE_VIDEO_PREAMBLE = 3'd2;
  localparam logic [2:0] MODE_DATA_PREAMBLE  = 3'd3;
  localparam logic [2:0] MODE_VIDEO_GUARD    = 3'd4;
  localparam logic [2:0] MODE_DATA_GUARD     = 3'd5;
  localparam logic [2:0] MODE_DATA_PAYLOAD   = 3'd6;

  logic [10:0] de_pipe;
  logic video_de_delayed;
  assign video_de_delayed = de_pipe[10];

  logic hdmi_mode_active, line_prepare, packet_prepare_second_window;
  logic packet_island_committed, symbol_payload_active, packet_start;
  logic [2:0] symbol_mode;

  hdmi_line_slot_scheduler #(
    .VIDEO_LOOKAHEAD_CYCLES(10),
    .SPREAD_PACKET_SLOTS(1'b1),
    .H_COUNT_WIDTH(16)
  ) u_dut (
    .pixel_clk(pixel_clk), .aresetn(aresetn),
    .h_total(16'd800), .h_active_size(16'd640),
    .h_sync_start(16'd656), .hsync_active_level(1'b0),
    .hdmi_mode_request(hdmi_mode_request), .video_profile_valid(1'b1),
    .hdmi_mode_active(hdmi_mode_active), .packet_active(packet_active),
    .video_de_lookahead(video_de_lookahead), .video_de_delayed(video_de_delayed),
    .hsync_delayed(hsync_delayed),
    .packet_loaded(packet_loaded), .packet_offer(packet_offer), .packet_cancel(packet_cancel),
    .line_prepare(line_prepare), .packet_prepare_second_window(packet_prepare_second_window),
    .packet_island_committed(packet_island_committed),
    .symbol_mode(symbol_mode), .symbol_payload_active(symbol_payload_active),
    .packet_start(packet_start)
  );

  logic past_valid = 1'b0;
  always_ff @(posedge pixel_clk) begin
    past_valid <= 1'b1;
    if (!past_valid) begin
      assume (!aresetn);
      de_pipe <= 11'd0;
    end else begin
      assume (aresetn);
      de_pipe <= {de_pipe[9:0], video_de_lookahead};
    end
  end

  always_ff @(posedge pixel_clk) begin
    if (past_valid && aresetn) begin
      // CTS 7-33 核心不变量：DVI 模式下绝不允许任何 HDMI 专有符号周期
      if (!hdmi_mode_active) begin
        assert ((symbol_mode == MODE_CONTROL) || (symbol_mode == MODE_VIDEO));
        assert (!packet_start);
        assert (!packet_island_committed);
      end
      // 非视频有效区绝不输出 MODE_VIDEO
      if (!video_de_delayed)
        assert (symbol_mode != MODE_VIDEO);
      // 输出 symbol_mode 永远落在 0..6 合法枚举内
      assert (symbol_mode <= MODE_DATA_PAYLOAD);

      cover (!hdmi_mode_active && symbol_mode == MODE_VIDEO);
      cover (hdmi_mode_active && symbol_mode == MODE_VIDEO_PREAMBLE);
      cover (hdmi_mode_active && symbol_mode == MODE_VIDEO_GUARD);
    end
  end
endmodule
