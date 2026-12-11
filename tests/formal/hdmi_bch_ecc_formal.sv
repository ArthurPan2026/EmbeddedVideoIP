`timescale 1ns/1ps
// 形式化证明：HDMI 1.4b BCH(32,24) 与 BCH(64,56) 多项式校验及单比特检错能力
module hdmi_bch_ecc_formal (
  input logic [23:0] hdr_data,
  input logic [55:0] sub_data,
  input logic [4:0]  hdr_flip_bit,
  input logic [5:0]  sub_flip_bit
);
  logic [7:0] hdr_ecc, sub_ecc;

  hdmi_bch_ecc #(.DATA_WIDTH(24)) u_hdr (.data_in(hdr_data), .ecc_out(hdr_ecc));
  hdmi_bch_ecc #(.DATA_WIDTH(56)) u_sub (.data_in(sub_data), .ecc_out(sub_ecc));

  function automatic logic [7:0] ref_bch32(input logic [31:0] codeword);
    logic [7:0] r;
    integer i;
    begin
      r = 8'h00;
      for (i = 0; i < 32; i = i + 1) begin
        if (r[0] ^ codeword[i])
          r = (r >> 1) ^ 8'h83;
        else
          r = (r >> 1);
      end
      ref_bch32 = r;
    end
  endfunction

  function automatic logic [7:0] ref_bch64(input logic [63:0] codeword);
    logic [7:0] r;
    integer i;
    begin
      r = 8'h00;
      for (i = 0; i < 64; i = i + 1) begin
        if (r[0] ^ codeword[i])
          r = (r >> 1) ^ 8'h83;
        else
          r = (r >> 1);
      end
      ref_bch64 = r;
    end
  endfunction

  logic [31:0] hdr_cw, hdr_cw_err;
  logic [63:0] sub_cw, sub_cw_err;
  always_comb begin
    hdr_cw = {hdr_ecc, hdr_data};
    sub_cw = {sub_ecc, sub_data};
    hdr_cw_err = hdr_cw ^ (32'd1 << hdr_flip_bit);
    sub_cw_err = sub_cw ^ (64'd1 << sub_flip_bit);
    // 无错码字综合征必为 0
    assert (ref_bch32(hdr_cw) == 8'h00);
    assert (ref_bch64(sub_cw) == 8'h00);
    // 任意单比特翻转必被检出（综合征非 0）
    assert (ref_bch32(hdr_cw_err) != 8'h00);
    assert (ref_bch64(sub_cw_err) != 8'h00);
  end
endmodule
