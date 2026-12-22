`timescale 1ps/1ps
// Equal input and output TMDS clocks with arbitrary phase. Recovered events
// traverse an unrelated AXIS clock before interval measurement at TX.
module tb_evip_ref_bridge;
 bit rx=0,tx=0,axis=0,reset=1,update=0,run=1;
 always #500 if(run) rx=!rx;
 initial begin #177; forever #500 tx=!tx; end
 always #337 axis=!axis;
 reg [19:0] n=6144,cts=27000;
 wire ce,ref_valid;
 evip_rx_reference #(.ACR_AGE_BITS(20)) source(rx,reset,n,cts,update,axis,!reset,ce,ref_valid);
 wire [19:0] measured;
 wire valid,fresh;
 hdmi_ref_interval #(.N(6144)) sink(axis,!reset,ce,tx,!reset,reset,20'd27000,measured,valid,fresh,8'd48);
 integer hits=0,low=0,high=0;
 always @(posedge tx) if(fresh) begin
   hits=hits+1;
   if(measured<low || measured>high || !valid) $fatal(1,"bad CTS %d [%d,%d]",measured,low,high);
 end
 task automatic interval(input integer test_cts);
   integer before_hits;
   reset=1;repeat(20) @(negedge rx);
   reset=0;cts=test_cts;update=1;@(negedge rx);update=0;
   low=test_cts-1; high=test_cts+1; before_hits=hits;
   repeat(180000) @(posedge tx);
   if(!valid || hits-before_hits<4) $fatal(1,"reference did not track");
 endtask
 initial begin
   interval(27000); interval(27027); interval(26973);
   @(negedge rx);run=0;
   repeat(32000) @(posedge tx);
   if(valid || ref_valid) $fatal(1,"stale reference");
   run=1; interval(27000);
   $display("REF_BRIDGE_PASS %d",hits);$finish;
 end
endmodule
