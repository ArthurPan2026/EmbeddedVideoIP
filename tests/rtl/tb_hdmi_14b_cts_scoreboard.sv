`timescale 1ns/1ps
module tb_hdmi_14b_cts_scoreboard;
  localparam logic [9:0] CLK_WORD = 10'b1111100000;
  localparam logic [9:0] C00 = 10'b1101010100, C01 = 10'b0010101011;
  localparam logic [9:0] T0 = 10'b1010011100, T1 = 10'b1001100011;
  localparam logic [9:0] T8 = 10'b1011001100, TC = 10'b1010001110;
  localparam logic [9:0] GUARD = 10'b0100110011;
  logic resetn = 0, sample_clk = 0, invert_n = 0;
  logic [3:0] p = '0;
  wire [3:0] n = ~p ^ {3'b0, invert_n};
  wire locked;
  wire [31:0] errors, control_symbols, video_symbols, video_periods, islands, packets;

  always #5 sample_clk = ~sample_clk;

  hdmi_14b_cts_scoreboard dut (
    .resetn(resetn), .serial_sample_clk(sample_clk),
    .tmds_clk_p(p[3]), .tmds_clk_n(n[3]), .tmds_data_p(p[2:0]), .tmds_data_n(n[2:0]),
    .locked(locked), .errors(errors), .control_symbols(control_symbols),
    .video_symbols(video_symbols), .video_periods(video_periods), .data_islands(islands),
    .packet_count(packets)
  );

  task automatic send_word(input logic [9:0] c0, c1, c2, clk_word = CLK_WORD,
                           input int start_bit = 0);
    for (int b = start_bit; b < 10; b++) begin
      @(negedge sample_clk);
      p = {clk_word[b], c2[b], c1[b], c0[b]};
    end
  endtask

  task automatic send_island(input bit corrupt_bch);
    repeat (8) send_word(C00, C01, C01);
    repeat (2) send_word(TC, GUARD, GUARD);
    // 空包及其 BCH 都为零。第二个包起始位置的 D3 仍为 1。
    for (int packet = 0; packet < 2; packet++) begin
      for (int b = 0; b < 32; b++)
        send_word(packet == 0 && b == 0 ? T0 : T8,
                  corrupt_bch && packet == 0 && b == 31 ? T1 : T0, T0);
    end
    repeat (2) send_word(TC, GUARD, GUARD);
  endtask

  initial begin
    repeat (3) @(negedge sample_clk);
    #1 resetn = 1;
    send_word(C00, C00, C00, CLK_WORD, 6);
    repeat (6) send_word(C00, C00, C00);
    repeat (8) send_word(C00, C01, C00);
    repeat (2) send_word(T8, GUARD, T8);
    send_word(10'h100, 10'h100, 10'h100);
    repeat (2) send_word(C00, C00, C00);
    send_island(0);
    @(posedge sample_clk);
    #1;
    if (!locked || errors != 0 || control_symbols == 0 || video_periods != 1 ||
        video_symbols != 1 || islands != 1 || packets != 2)
      $fatal(1, "scoreboard valid stream: lock=%b errors=%0d control=%0d video=%0d/%0d islands=%0d packets=%0d",
             locked, errors, control_symbols, video_periods, video_symbols, islands, packets);

    send_island(1);
    @(posedge sample_clk);
    #1;
    if (errors != 1 || packets != 3) $fatal(1, "scoreboard did not isolate the bad BCH packet");
    send_word(C00, C00, C00, 10'h000);
    @(posedge sample_clk);
    #1;
    if (locked || errors != 2) $fatal(1, "scoreboard did not detect clock loss");
    repeat (6) send_word(C00, C00, C00);
    @(posedge sample_clk);
    #1;
    if (!locked || errors != 2) $fatal(1, "scoreboard did not reacquire clock");
    @(negedge sample_clk);
    invert_n = 1;
    @(posedge sample_clk);
    #1;
    if (errors != 3) $fatal(1, "scoreboard did not detect a differential fault");
    $display("TEST_PASS: hdmi_14b_cts_scoreboard");
    $finish;
  end
endmodule
