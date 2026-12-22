`timescale 1ns/1ps
// 光栅时序发生器形式化属性：检查计数边界、像素输出映射与渐进扫描状态。
module hdmi_video_timing_gen_formal (
  input logic pixel_clk,
  input logic resetn,
  input logic enable,
  input logic [3:0] timing_profile
);
  logic active_video, hblank, vblank, hsync, vsync, field;

  hdmi_video_timing_gen u_dut (
    .pixel_clk(pixel_clk), .resetn(resetn), .enable(enable), .timing_profile(timing_profile),
    .ACTIVE_VIDEO(active_video), .HBLANK(hblank), .VBLANK(vblank),
    .HSYNC(hsync), .VSYNC(vsync), .FIELD(field)
  );

  logic past_valid = 1'b0;
  logic [1:0] reset_cycles = 0;
  always_ff @(posedge pixel_clk) begin
    past_valid <= 1'b1;
    if (reset_cycles != 2'd3) reset_cycles <= reset_cycles + 1'b1;
    if (reset_cycles < 2) assume (!resetn);
    else assume (resetn);
    if (reset_cycles >= 2) begin
      if (past_valid && u_dut.profile_valid) begin
        assert (u_dut.h_count < u_dut.h_total_cfg);
        assert (u_dut.v_count < u_dut.v_total_cfg);
        assert (active_video == ((u_dut.h_count < u_dut.raster.width) &&
                                 (u_dut.v_count < u_dut.raster.height)));
        assert (hblank == (u_dut.h_count >= u_dut.raster.width));
        assert (vblank == (u_dut.v_count >= u_dut.raster.height));
      end
      if (u_dut.profile_active == 4'd3) begin
        assert (u_dut.profile_valid);
        assert (u_dut.h_total_cfg == 2200);
        assert (u_dut.v_total_cfg == 1125);
      end
      if (!u_dut.profile_valid)
        assert (!active_video && hblank && vblank);
      if ($past(resetn) && u_dut.profile_active != $past(u_dut.profile_active))
        assert (u_dut.h_count == 0 && u_dut.v_count == 0);
      assert (!field);
      cover (active_video && u_dut.h_count == 7);
      cover (u_dut.profile_active == 4'd8 && active_video);
      cover (!u_dut.profile_valid);
    end
  end
endmodule
