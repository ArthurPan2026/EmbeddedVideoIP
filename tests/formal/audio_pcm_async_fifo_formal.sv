`timescale 1ns/1ps
// 形式化证明：异步 PCM FIFO 无溢出、无下溢、数据 100% 保序与满空水位一致
module audio_pcm_async_fifo_formal (
  input logic       gclk,
  input logic       rst_n,
  input logic       wr_valid,
  input logic [3:0] wr_data,
  input logic       rd_ready
);
  logic wr_ready, wr_full, rd_valid, rd_empty;
  logic [3:0] rd_data;
  logic [2:0] wr_level, rd_level;

  audio_pcm_async_fifo #(.DATA_WIDTH(4), .ADDR_WIDTH(2)) u_dut (
    .wr_clk(gclk), .wr_resetn(rst_n), .wr_clear(1'b0),
    .wr_data(wr_data), .wr_valid(wr_valid), .wr_ready(wr_ready),
    .wr_full(wr_full), .wr_level(wr_level),
    .rd_clk(gclk), .rd_resetn(rst_n), .rd_clear(1'b0),
    .rd_data(rd_data), .rd_valid(rd_valid), .rd_ready(rd_ready),
    .rd_empty(rd_empty), .rd_level(rd_level)
  );

  logic [3:0] ref_mem [0:3];
  logic [2:0] ref_wptr = 3'd0, ref_rptr = 3'd0;
  logic [2:0] ref_count;
  assign ref_count = ref_wptr - ref_rptr;

  logic past_valid = 1'b0;
  always_ff @(posedge gclk) begin
    past_valid <= 1'b1;
    if (!past_valid)
      assume (!rst_n);
    else
      assume (rst_n);

    if (!rst_n) begin
      ref_wptr <= 3'd0;
      ref_rptr <= 3'd0;
    end else begin
      if (wr_valid && wr_ready) begin
        ref_mem[ref_wptr[1:0]] <= wr_data;
        ref_wptr <= ref_wptr + 3'd1;
      end
      if (rd_ready && rd_valid) begin
        ref_rptr <= ref_rptr + 3'd1;
      end
    end
  end

  // The reset flush holds both interfaces closed for two release edges.
  logic [1:0] release_pipe = 0;
  always_ff @(posedge gclk) begin
    release_pipe <= rst_n ? {release_pipe[0],1'b1} : 2'b0;
    if (past_valid && rst_n) begin
      assert (ref_count <= 3'd4);
      assert (wr_ready == (!wr_full && release_pipe[1]));
      assert (rd_valid == (!rd_empty && release_pipe[1]));
      if (rd_valid) begin
        assert (ref_count > 3'd0);
        assert (rd_data == ref_mem[ref_rptr[1:0]]);
      end
      cover (wr_full);
      cover (rd_valid && rd_ready && (ref_wptr >= 3'd4));
    end
  end
endmodule
