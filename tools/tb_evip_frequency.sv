// 8-20 digital frequency detector only. Unmodelled vendor primitives
// are left open (-i). Drive the actual BUFG monitor output at each limit.
`timescale 1ps/1ps
module tb_evip_frequency;
 reg ctrl=0, resetn=0, clk=0;
 integer half_ps;
 always #5000 ctrl=~ctrl;
 initial begin
   if(!$value$plusargs("half=%d",half_ps)) $fatal(1,"missing half period");
   forever #(half_ps) clk=~clk;
 end
 evip_rx_phy dut(.aclk(ctrl),.aresetn(resetn));
 initial begin
   force dut.measure_clk=clk;
   repeat(10) @(negedge ctrl);
   resetn=1;
   repeat(400005) @(negedge ctrl);
   if (^dut.clock_khz===1'bx || ^dut.active_band===1'bx) $fatal(1,"unknown detector output");
   $display("DETECT %d %d",dut.clock_khz,dut.active_band);
   $finish;
 end
endmodule
