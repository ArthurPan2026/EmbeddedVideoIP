`timescale 1ns/1ps
// 形式化证明：TMDS 8b/10b 编码无损可逆、Control 码字合法、Guard Band 精确
module hdmi_tmds_symbol_encoder_formal (
  input logic        pixel_clk,
  input logic        resetn,
  input logic [2:0]  mode,
  input logic [23:0] video_rgb,
  input logic        hsync,
  input logic        vsync,
  input logic [3:0]  ctl_bits,
  input logic [8:0]  packet_data
);
  logic [9:0] lane0, lane1, lane2;

  hdmi_tmds_symbol_encoder u_dut (
    .pixel_clk(pixel_clk), .resetn(resetn), .mode(mode),
    .video_rgb(video_rgb), .hsync(hsync), .vsync(vsync),
    .ctl_bits(ctl_bits), .packet_data(packet_data),
    .lane0_symbol(lane0), .lane1_symbol(lane1), .lane2_symbol(lane2)
  );

  // 独立 TMDS 10b->8b 黄金解码器
  function automatic logic [7:0] tmds_decode(input logic [9:0] sym);
    logic [7:0] d, res;
    integer i;
    begin
      d = sym[9] ? ~sym[7:0] : sym[7:0];
      res[0] = d[0];
      if (sym[8]) begin
        for (i = 1; i < 8; i = i + 1)
          res[i] = d[i] ^ d[i-1];
      end else begin
        for (i = 1; i < 8; i = i + 1)
          res[i] = ~(d[i] ^ d[i-1]);
      end
      tmds_decode = res;
    end
  endfunction

  function automatic logic is_ctrl_sym(input logic [9:0] sym);
    is_ctrl_sym = (sym == 10'b1101010100) || (sym == 10'b0010101011) ||
                  (sym == 10'b0101010100) || (sym == 10'b1010101011);
  endfunction

  logic past_valid = 1'b0;
  always_ff @(posedge pixel_clk) begin
    past_valid <= 1'b1;
    if (!past_valid)
      assume (!resetn);
    else
      assume (resetn);
  end

  always_ff @(posedge pixel_clk) begin
    if (past_valid && resetn && $past(resetn)) begin
      case ($past(mode))
        3'd0: begin // CONTROL
          assert (is_ctrl_sym(lane0));
          assert (is_ctrl_sym(lane1));
          assert (is_ctrl_sym(lane2));
        end
        3'd1: begin // VIDEO: R[23:16]->lane2, B[15:8]->lane0, G[7:0]->lane1
          assert (tmds_decode(lane0) == $past(video_rgb[15:8]));
          assert (tmds_decode(lane1) == $past(video_rgb[7:0]));
          assert (tmds_decode(lane2) == $past(video_rgb[23:16]));
        end
        3'd4: begin // VIDEO GUARD BAND (HDMI 1.4b 5.2.2.1)
          assert (lane0 == 10'b1011001100);
          assert (lane1 == 10'b0100110011);
          assert (lane2 == 10'b1011001100);
        end
        3'd5: begin // DATA ISLAND GUARD BAND (HDMI 1.4b 5.2.3.3)
          assert (lane1 == 10'b0100110011);
          assert (lane2 == 10'b0100110011);
        end
        default: begin end
      endcase
      cover ($past(mode) == 3'd1);
      cover ($past(mode) == 3'd4);
      cover ($past(mode) == 3'd5);
    end
  end
endmodule
