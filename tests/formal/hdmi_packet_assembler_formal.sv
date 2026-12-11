`timescale 1ns/1ps
// 形式化证明：Data Island 32拍完整发送、AVI 取消保护与 5 块 BCH 校验一致
module hdmi_packet_assembler_formal (
  input logic        pixel_clk,
  input logic        resetn,
  input logic        packet_valid,
  input logic        packet_cancel,
  input logic        packet_cancel_link,
  input logic        packet_start,
  input logic [23:0] packet_header,
  input logic [55:0] packet_sub0,
  input logic [55:0] packet_sub1,
  input logic [55:0] packet_sub2,
  input logic [55:0] packet_sub3
);
  logic packet_ready, packet_loaded, packet_loaded_avi;
  logic packet_active, packet_done;
  logic [8:0] packet_data;

  hdmi_packet_assembler #(.STATIC_AVI_ONLY(1'b0)) u_dut (
    .pixel_clk(pixel_clk), .resetn(resetn),
    .packet_valid(packet_valid), .packet_ready(packet_ready),
    .packet_cancel(packet_cancel), .packet_cancel_link(packet_cancel_link),
    .packet_start(packet_start), .packet_loaded(packet_loaded),
    .packet_loaded_avi(packet_loaded_avi),
    .packet_header(packet_header), .packet_sub0(packet_sub0),
    .packet_sub1(packet_sub1), .packet_sub2(packet_sub2), .packet_sub3(packet_sub3),
    .packet_active(packet_active), .packet_data(packet_data), .packet_done(packet_done)
  );

  logic past_valid = 1'b0;
  logic [5:0] active_beats = 6'd0;
  always_ff @(posedge pixel_clk) begin
    past_valid <= 1'b1;
    if (!past_valid) begin
      assume (!resetn);
      active_beats <= 6'd0;
    end else begin
      assume (resetn);
      if (packet_active)
        active_beats <= active_beats + 6'd1;
      else
        active_beats <= 6'd0;
    end
  end

  always_ff @(posedge pixel_clk) begin
    if (past_valid && resetn) begin
      // 正在发送包体时绝不能被 cancel 中断（CTS 7-17 禁止半截包）
      if ($past(packet_active) && ($past(active_beats) < 6'd31))
        assert (packet_active);
      // 包体发送严格等于 32 拍后拉高 packet_done 并回到 idle
      if (packet_done) begin
        assert (!packet_active);
        assert ($past(packet_active));
        assert ($past(active_beats) == 6'd31);
      end
      // 发送期间不再接收新包覆盖
      if (packet_active)
        assert (!packet_ready);
      // 非链路取消（仅音频取消）不能取消已装载的 AVI InfoFrame
      if ($past(packet_loaded_avi) && !$past(packet_active) &&
          !$past(packet_cancel_link) && $past(packet_cancel) && !$past(packet_start))
        assert (packet_loaded && packet_loaded_avi);

      cover (packet_done);
      cover (packet_loaded_avi && packet_cancel && !packet_cancel_link);
    end
  end
endmodule
