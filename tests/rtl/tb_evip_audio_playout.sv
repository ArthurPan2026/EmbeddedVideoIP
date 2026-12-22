`timescale 1ns/1ps
module tb_evip_audio_playout;
  bit clk=0,rst_n=0,tick=0,available=0,prefilled=0,reference_ok=1,resync_ack=0,out_ready=1;
  reg [2:0] command=0;
  reg [47:0] head=0;
  reg [3:0] seq_id=0;
  always #5 clk=~clk;
  wire [2:0] pop,flush,paused,drain,needs_sync,out_valid;
  wire [47:0] out_data[0:2];
  wire [31:0] gaps[0:2],discarded[0:2],silence[0:2],missed[0:2];
  wire [3:0] position[0:2];
  for(genvar i=0;i<3;i++) begin
    evip_audio_playout #(.SEQ_WIDTH(4),.HAS_SEQUENCE(i==0),.CAN_PAUSE(i!=0),.PRESERVE(i==1)) p(
      clk,rst_n,tick,command,head,seq_id,available,prefilled,reference_ok,resync_ack,
      pop[i],flush[i],paused[i],drain[i],needs_sync[i],out_data[i],out_valid[i],out_ready,
      gaps[i],discarded[i],silence[i],missed[i],position[i]);
  end
  task automatic cycle(input integer cmd,id, input bit present,input bit sample);
    command=cmd;seq_id=id;head=id+100;available=present;tick=sample;
    @(negedge clk);
  endtask
  initial begin
    repeat(3) @(negedge clk);rst_n=1;prefilled=1;
    cycle(0,15,1,1);
    if(position[0]!==0 || out_data[0]!==115) $fatal(1,"wrap");
    cycle(0,0,0,1);
    if(gaps[0]!==1 || !needs_sync[2] || position[1]!==1) $fatal(1,"underrun");
    prefilled=0;
    cycle(0,0,1,0);
    if(discarded[0]!==1 || pop[1] || pop[2]) $fatal(1,"late or early refill");
    prefilled=1;resync_ack=1;
    cycle(0,1,1,1);resync_ack=0;
    if(out_data[0]!==101 || out_data[1]!==101 || needs_sync[2]) $fatal(1,"resume");
    cycle(2,2,1,1);
    if(paused!==6 || position[0]!==3 || position[1]!==2 || out_data[0]!==0) $fatal(1,"pause");
    cycle(1,3,1,1);
    if(position[0]!==4 || out_data[0]!==0 || gaps[0]!==1) $fatal(1,"mute");
    cycle(0,4,1,1);out_ready=0;
    cycle(3,5,1,1);
    if(flush!==7 || drain!==1 || out_data[0]!==104 || missed[0]!==1) $fatal(1,"stall");
    out_ready=1;cycle(3,5,0,1);
    if(out_data[0]!==0 || position[0]!==0) $fatal(1,"stop");
    cycle(4,5,1,1);
    if(out_valid!==0 || pop!==0) $fatal(1,"disable");
    cycle(0,9,1,1);
    if(out_data[0]!==109) $fatal(1,"restart");
    $display("PLAYOUT_PASS");$finish;
  end
endmodule
