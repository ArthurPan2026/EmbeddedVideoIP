`timescale 1ns/1ps
// 光栅时序发生器形式化属性：检查计数边界、像素输出映射与渐进扫描状态。
module hdmi_video_timing_gen_formal (
  input logic pixel_clk,
  input logic resetn,
  input logic enable,
  input logic [1:0] timing_profile
);
  logic active_video, hblank, vblank, hsync, vsync, field;

  hdmi_video_timing_gen #(
    .VGA_H_TOTAL(8), .VGA_H_ACTIVE(4), .VGA_H_FRONT(1), .VGA_H_SYNC(1),
    .VGA_V_TOTAL(6), .VGA_V_ACTIVE(3), .VGA_V_FRONT(1), .VGA_V_SYNC(1),
    .HD720_H_TOTAL(10), .HD720_H_ACTIVE(6), .HD720_H_FRONT(1), .HD720_H_SYNC(2),
    .HD720_V_TOTAL(7), .HD720_V_ACTIVE(4), .HD720_V_FRONT(1), .HD720_V_SYNC(1),
    .HD1080_H_TOTAL(12), .HD1080_H_ACTIVE(8), .HD1080_H_FRONT(1), .HD1080_H_SYNC(2),
    .HD1080_V_TOTAL(8), .HD1080_V_ACTIVE(5), .HD1080_V_FRONT(1), .HD1080_V_SYNC(1)
  ) u_dut (
    .pixel_clk(pixel_clk), .resetn(resetn), .enable(enable), .timing_profile(timing_profile),
    .ACTIVE_VIDEO(active_video), .HBLANK(hblank), .VBLANK(vblank),
    .HSYNC(hsync), .VSYNC(vsync), .FIELD(field)
  );

  logic past_valid = 1'b0;
  logic [1:0] reset_cycles = 0;
  always_ff @(posedge pixel_clk) begin
    past_valid <= 1'b1;
    if (!resetn) reset_cycles <= 0;
    else if (reset_cycles != 2'd3) reset_cycles <= reset_cycles + 1'b1;
    if (reset_cycles < 2) assume (!resetn);
    else assume (resetn);
    if (reset_cycles >= 2) begin
      if (past_valid && u_dut.profile_valid) begin
        assert (u_dut.h_count < u_dut.h_total_cfg);
        assert (u_dut.v_count < u_dut.v_total_cfg);
        assert (active_video == ((u_dut.h_count < u_dut.h_active_cfg) &&
                                 (u_dut.v_count < u_dut.v_active_cfg)));
        assert (hblank == (u_dut.h_count >= u_dut.h_active_cfg));
        assert (vblank == (u_dut.v_count >= u_dut.v_active_cfg));
      end
      if (u_dut.profile_active == 2'b11) begin
        assert (u_dut.profile_valid);
        assert (u_dut.h_total_cfg == 12);
        assert (u_dut.v_total_cfg == 8);
      end
      assert (!field);
      cover (u_dut.profile_active == 2'd0 && u_dut.h_count == 7 && u_dut.v_count == 5);
      cover (u_dut.profile_active == 2'd1 && u_dut.h_count == 9 && u_dut.v_count == 6);
      cover (u_dut.profile_active == 2'd2 && u_dut.h_count == 11 && u_dut.v_count == 7);
    end
  end
endmodule
