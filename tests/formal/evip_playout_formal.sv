module evip_playout_formal(
 input wire clk,tick,available,prefilled,reference_ok,resync_ack,out_ready,
 input wire [2:0] command,input wire [47:0] head,input wire [31:0] seq_id);
 reg rst_n=0;
 always @(posedge clk) rst_n<=1;
 for(genvar i=0;i<3;i++) begin
   wire pop,flush,paused,drain,needs_sync,out_valid;
   wire [47:0] out_data;
   wire [31:0] gaps,discarded,silence,missed_ticks,position;
   evip_audio_playout #(.HAS_SEQUENCE(i==0),.CAN_PAUSE(i!=0),.PRESERVE(i==1)) dut(.*);
   always @(posedge clk) if(rst_n) begin
     assert(!pop || (available && reference_ok && !paused && !flush));
     if ($past(rst_n)) begin
       if ($past(out_valid && !out_ready)) begin
         assert(out_valid); assert($stable(out_data));
       end
       if ($past(flush)) begin
         assert(position==0); assert(!needs_sync);
       end
       if ($past(paused)) assert($stable(position));
       if ($past(command!=0 && tick && (!out_valid || out_ready))) begin
         if ($past(command>=4)) assert(!out_valid);
         else begin assert(out_valid); assert(out_data==0); end
       end
       if ($past(needs_sync && resync_ack)) assert(!needs_sync);
       if (i==1 && !$past(pop || flush)) assert($stable(position));
     end
     cover(out_valid && !out_ready && out_data!=0);
     cover(gaps!=0 && pop && tick && !flush);
     if(i==2) cover(needs_sync && resync_ack && tick);
   end
 end
endmodule
