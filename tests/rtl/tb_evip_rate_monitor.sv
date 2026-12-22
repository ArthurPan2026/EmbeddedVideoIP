`timescale 1ns/1ps
module tb_evip_rate_monitor;
  bit clk=0,rst_n=0,ref_ce=0,ref_valid=1;
  reg [1:0] policy=2;
  reg [2:0] selected=2;
  wire [2:0] rate;
  wire [31:0] window_cycles,losses;
  wire measured,locked,holdover,local_fallback;
  always #5 clk=!clk;
  evip_rate_monitor #(.CLOCK_HZ(27000000),.WINDOW(16),.HOLD_CYCLES(3000)) dut(.*);
  task automatic drive(input integer fs,edges);
    integer phase;
    phase=0;
    repeat(edges) begin
      while(phase+fs < 27000000) begin
        phase=phase+fs;ref_ce=0;@(negedge clk);
      end
      phase=phase+fs-27000000;ref_ce=1;@(negedge clk);ref_ce=0;
    end
  endtask
  task automatic check(input integer fs,id);
    drive(fs,65);
    if(!locked || rate!=id || window_cycles<432000000/fs-1 ||
        window_cycles>432000000/fs+1) $fatal(1,"rate %d id %d cycles %d",fs,rate,window_cycles);
  endtask
  initial begin
    repeat(3) @(negedge clk); rst_n=1;
    check(32000,0);check(44100,1);check(48000,2);check(88200,3);
    check(96000,4);check(176400,5);check(192000,6);
    check(48048,2); check(47952,2);
    repeat(1800) @(negedge clk);
    if(locked || !holdover) $fatal(1,"short loss");
    repeat(3100) @(negedge clk);
    if(!local_fallback || locked) $fatal(1,"fallback");
    policy=0;drive(44100,65);
    if(locked) $fatal(1,"wrong fixed rate");
    check(48000,2);
    policy=1;selected=1;
    check(44100,1);
    ref_valid=0;repeat(2) @(negedge clk);
    if(locked || !holdover || losses==0) $fatal(1,"invalid");
    $display("RATE_MONITOR_PASS");$finish;
  end
endmodule
