`timescale 1ns/1ps
// 形式化证明：AVI InfoFrame (CTS 7-27)、Audio InfoFrame (CTS 7-31)、
// Audio Sample Packet Layout=0 HB1/HB2 合法组合表与 192 帧 B 位 (CTS 7-28 / 7-32)
module hdmi_infoframes_and_layout_formal (
  input logic [7:0]  video_vic,
  input logic        output_color_ycbcr,
  input logic [2:0]  sample_count,
  input logic [3:0]  sample_flat,
  input logic [7:0]  first_frame_index,
  input logic [47:0] s0, s1, s2, s3
);
  logic [23:0] avi_hdr, aud_if_hdr, asp_hdr;
  logic [55:0] avi_sub0, avi_sub1, avi_sub2, avi_sub3;
  logic [55:0] aif_sub0, aif_sub1, aif_sub2, aif_sub3;
  logic [55:0] asp_sub0, asp_sub1, asp_sub2, asp_sub3;

  wire [55:0] avi [0:3], aif [0:3], asp [0:3];
  wire [47:0] stereo [0:3];
  assign {stereo[3],stereo[2],stereo[1],stereo[0]}={s3,s2,s1,s0};
  assign {avi_sub3,avi_sub2,avi_sub1,avi_sub0}={avi[3],avi[2],avi[1],avi[0]};
  assign {aif_sub3,aif_sub2,aif_sub1,aif_sub0}={aif[3],aif[2],aif[1],aif[0]};
  assign {asp_sub3,asp_sub2,asp_sub1,asp_sub0}={asp[3],asp[2],asp[1],asp[0]};
  hdmi_avi_infoframe #(
    .COLOR_MODE(0), .DYNAMIC_COLOR_MODE(1'b1), .COLORIMETRY(1), .YCC_RANGE(0)
  ) u_avi (
    .video_vic(video_vic), .output_color_ycbcr(output_color_ycbcr),
    .header(avi_hdr),
    .subpacket(avi)
  );

  hdmi_audio_infoframe #(.AUDIO_SAMPLE_RATE_HZ(48_000), .AUDIO_SAMPLE_SIZE_BITS(24)) u_aud_if (
    .header(aud_if_hdr),
    .subpacket(aif)
  );

  hdmi_audio_sample_packet #(.AUDIO_SAMPLE_RATE_HZ(48_000)) u_asp (
    .stereo_sample(stereo),
    .sample_count(sample_count), .sample_flat(sample_flat),
    .first_frame_index(first_frame_index),
    .header(asp_hdr),
    .subpacket(asp)
  );

  logic [7:0] avi_sum, aif_sum;
  logic [7:0] idx0, idx1, idx2, idx3;

  always_comb begin
    // --- CTS 7-27: AVI InfoFrame ---
    assert (avi_hdr == {8'h0D, 8'h02, 8'h82});
    avi_sum = avi_hdr[7:0] + avi_hdr[15:8] + avi_hdr[23:16]
            + avi_sub0[7:0]   + avi_sub0[15:8]  + avi_sub0[23:16] + avi_sub0[31:24]
            + avi_sub0[39:32] + avi_sub0[47:40] + avi_sub0[55:48]
            + avi_sub1[7:0]   + avi_sub1[15:8]  + avi_sub1[23:16] + avi_sub1[31:24]
            + avi_sub1[39:32] + avi_sub1[47:40] + avi_sub1[55:48];
    assert (avi_sum == 8'h00);
    if (!output_color_ycbcr)
      assert (avi_sub0[14:13] == 2'b00); // PB1[6:5] == RGB
    else
      assert (avi_sub0[14:13] == 2'b10); // PB1[6:5] == YCbCr 4:4:4

    // --- CTS 7-31: Audio InfoFrame ---
    assert (aud_if_hdr == {8'h0A, 8'h01, 8'h84});
    aif_sum = aud_if_hdr[7:0] + aud_if_hdr[15:8] + aud_if_hdr[23:16]
            + aif_sub0[7:0]   + aif_sub0[15:8]  + aif_sub0[23:16] + aif_sub0[31:24]
            + aif_sub0[39:32] + aif_sub0[47:40] + aif_sub0[55:48]
            + aif_sub1[7:0]   + aif_sub1[15:8]  + aif_sub1[23:16] + aif_sub1[31:24];
    assert (aif_sum == 8'h00);
    assert (aif_sub0[15:12] == 4'h0); // CT=0
    assert (aif_sub0[11] == 1'b0);    // PB1[3]=0
    assert (aif_sub0[10:8] == 3'd1);  // CC=1 (2ch)
    assert (aif_sub0[20:16] == 5'd0); // SF=0, SS=0
    assert (aif_sub0[39:32] == 8'h00);// CA=0x00
    assert (aif_sub0[55:48] == 8'h00);// PB6=0
    assert (aif_sub1 == 56'd0);       // PB7..13=0
    assert (aif_sub2 == 56'd0);       // PB14..20=0
    assert (aif_sub3 == 56'd0);       // PB21..27=0

    // --- CTS 7-32 & 7-28: Audio Sample Packet Layout=0 ---
    assume (sample_count <= 3'd4);
    assume (first_frame_index < 8'd192);
    assert (asp_hdr[7:0] == 8'h02);
    assert (asp_hdr[12] == 1'b0);
    assert (asp_hdr[15:13] == 3'b000);
    case (sample_count)
      3'd0: assert (asp_hdr[11:8] == 4'b0000);
      3'd1: assert (asp_hdr[11:8] == 4'b0001);
      3'd2: assert (asp_hdr[11:8] == 4'b0011);
      3'd3: assert (asp_hdr[11:8] == 4'b0111);
      default: assert (asp_hdr[11:8] == 4'b1111);
    endcase

    // CTS 7-32: SP[i]==0 -> Flat[i]==0 && B[i]==0
    if (!asp_hdr[8])  assert (!asp_hdr[16] && !asp_hdr[20]);
    if (!asp_hdr[9])  assert (!asp_hdr[17] && !asp_hdr[21]);
    if (!asp_hdr[10]) assert (!asp_hdr[18] && !asp_hdr[22]);
    if (!asp_hdr[11]) assert (!asp_hdr[19] && !asp_hdr[23]);

    // CTS 7-28: B[i] 仅在 192 帧块首帧（idx==0）置位
    idx0 = first_frame_index;
    idx1 = (first_frame_index + 8'd1 >= 8'd192) ? (first_frame_index + 8'd1 - 8'd192) : (first_frame_index + 8'd1);
    idx2 = (first_frame_index + 8'd2 >= 8'd192) ? (first_frame_index + 8'd2 - 8'd192) : (first_frame_index + 8'd2);
    idx3 = (first_frame_index + 8'd3 >= 8'd192) ? (first_frame_index + 8'd3 - 8'd192) : (first_frame_index + 8'd3);
    if (asp_hdr[8])  assert (asp_hdr[20] == (idx0 == 8'd0));
    if (asp_hdr[9])  assert (asp_hdr[21] == (idx1 == 8'd0));
    if (asp_hdr[10]) assert (asp_hdr[22] == (idx2 == 8'd0));
    if (asp_hdr[11]) assert (asp_hdr[23] == (idx3 == 8'd0));
  end
endmodule
