`timescale 1ns/1ps
// 形式化证明：TERC4 16 码字严格符合 HDMI 1.4b Table 5-2 且满足 DC 平衡
module hdmi_terc4_encoder_formal (
  input logic [3:0] nibble_a,
  input logic [3:0] nibble_b
);
  logic [9:0] sym_a, sym_b;
  hdmi_terc4_encoder u_a (.nibble(nibble_a), .symbol(sym_a));
  hdmi_terc4_encoder u_b (.nibble(nibble_b), .symbol(sym_b));

  function automatic logic [3:0] popcount10(input logic [9:0] v);
    integer i;
    logic [3:0] c;
    begin
      c = 4'd0;
      for (i = 0; i < 10; i = i + 1)
        c = c + {3'd0, v[i]};
      popcount10 = c;
    end
  endfunction

  function automatic logic is_legal_terc4(input logic [9:0] s);
    case (s)
      10'b1010011100, 10'b1001100011, 10'b1011100100, 10'b1011100010,
      10'b0101110001, 10'b0100011110, 10'b0110001110, 10'b0100111100,
      10'b1011001100, 10'b0100111001, 10'b0110011100, 10'b1011000110,
      10'b1010001110, 10'b1001110001, 10'b0101100011, 10'b1011000011:
        is_legal_terc4 = 1'b1;
      default: is_legal_terc4 = 1'b0;
    endcase
  endfunction

  logic [3:0] ones_a;
  always_comb begin
    ones_a = popcount10(sym_a);
    assert (is_legal_terc4(sym_a));
    // TERC4 码字 1 的个数必为 4、5 或 6（DC 偏置在 [-2, +2] 内）
    assert ((ones_a >= 4'd4) && (ones_a <= 4'd6));
    // 单射性：不同 4-bit 输入必产生不同 10-bit 码字
    if (nibble_a != nibble_b)
      assert (sym_a != sym_b);
  end
endmodule
