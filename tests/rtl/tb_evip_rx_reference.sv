`timescale 1ns/1ps
module tb_evip_rx_reference;
  bit pix=0, axis=0, run=1, reset=1, update=0;
  logic [19:0] n=6144,cts=27000;
  wire ce, valid;
  always #5 if(run) pix=~pix;
  always #2.5 axis=~axis;
  evip_rx_reference #(.ACR_AGE_BITS(17),.GAP_BITS(12)) dut(pix,reset,n,cts,update,axis,!reset,ce,valid);
  integer count=0;
  always @(posedge axis) if (ce) begin
    if (!valid) $fatal(1,"invalid pulse");
    count<=count+1;
  end
  task automatic send_acr(input integer nn,cc);
    @(negedge pix); n=nn;cts=cc;update=1;
    @(negedge pix); update=0;
  endtask
  task automatic check_rate(input integer nn,cc,expected);
    integer start;
    send_acr(nn,cc);
    repeat(3000) @(posedge pix);
    if(!valid) $fatal(1,"no lock");
    start=count;
    repeat(27000) @(posedge pix);
    if(count-start!=expected) $fatal(1,"expected %0d got %0d",expected,count-start);
  endtask
  initial begin
    repeat(12) @(negedge pix); reset=0;
    check_rate(4096,27000,32);
    check_rate(6144,27000,48);
    check_rate(12288,27000,96);
    check_rate(24576,27000,192);
    check_rate(6272,30000,44);
    check_rate(12544,30000,88);
    check_rate(25088,30000,176);
    @(negedge pix);run=0;
    repeat(4200) @(posedge axis);
    if(valid || ce) $fatal(1,"stopped pixel clock");
    run=1;
    repeat(3500) @(posedge pix);
    if(valid || ce) $fatal(1,"restart without a new ACR");
    check_rate(6144,27000,48);
    repeat(132000) @(posedge pix);
    if(valid || ce) $fatal(1,"stale reference");
    check_rate(6144,27000,48);
    send_acr(6144,0);
    repeat(10) @(posedge axis);
    if(valid || ce) $fatal(1,"invalid ratio");
    $display("RX_REFERENCE_PASS"); $finish;
  end
endmodule
