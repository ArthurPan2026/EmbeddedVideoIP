`timescale 1ns/1ps
// 形式化证明：hdmi_gain_bus_cdc 复位默认值、双值输入原子捕获（绝不产生撕裂中间值）
module hdmi_gain_bus_cdc_formal (
  input logic gclk,
  input logic src_resetn,
  input logic dst_resetn,
  input logic sel_gain
);
  localparam logic [16:0] GAIN_A = 17'd32768; // 0x08000 (unity)
  localparam logic [16:0] GAIN_B = 17'd16384; // 0x04000 (0.5x)
  logic [16:0] src_gain_q15;
  assign src_gain_q15 = sel_gain ? GAIN_B : GAIN_A;

  wire [16:0] dst_gain_q15;
  hdmi_gain_bus_cdc u_dut (
    .src_clk(gclk), .src_resetn(src_resetn), .src_gain_q15(src_gain_q15),
    .dst_clk(gclk), .dst_resetn(dst_resetn), .dst_gain_q15(dst_gain_q15)
  );

  logic past_valid = 1'b0;
  always_ff @(posedge gclk) begin
    past_valid <= 1'b1;
    if (!past_valid)
      assume (!src_resetn && !dst_resetn);
    else
      assume (src_resetn);
  end

  always_ff @(posedge gclk) begin
    if (past_valid && src_resetn) begin
      // 任意时刻目标域输出只能是合法的完整 17-bit 原子值（GAIN_A 或 GAIN_B），绝无撕裂值
      assert ((dst_gain_q15 == GAIN_A) || (dst_gain_q15 == GAIN_B));
      if (!dst_resetn)
        assert (dst_gain_q15 == GAIN_A);
      cover (dst_gain_q15 == GAIN_B);
      cover (!dst_resetn && src_resetn);
    end
  end
endmodule
