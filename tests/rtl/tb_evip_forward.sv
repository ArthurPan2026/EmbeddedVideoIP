`timescale 1ps/1ps
// Recovered 48 kHz + PCM bursts cross from a 27 MHz pixel clock to
// the 100 MHz audio clock. Stopping the reference must not stop PCM timing.
module tb_evip_forward;
 bit pixel,clk,reset=1,source_on=1;
 always #18519 pixel=!pixel;
 always #5000 clk=!clk;
 integer cycles=0,played=0,zeros=0;
 logic [23:0] sent=0;
 wire blocked,valid,ready,ref_ce,ref_valid,tick,active,pcm_valid;
 wire [47:0] data,pcm;
 wire [16:0] status;
 wire [2:0] rate;
 wire [31:0] missed,losses;
 bit [16:0] control=17'h1fe80;
 wire push=source_on && cycles>=2250 && cycles%2250<4 && !reset;
 always @(posedge pixel) if(!reset) begin
   cycles<=cycles+1;
   if(push) begin
     if(blocked) $fatal(1,"upstream overflow");
     sent<=sent+1;
   end
 end
 evip_rx_fifo #(.WIDTH(48),.DEPTH(512)) fifo(
   pixel,reset,clk,!reset,reset,push,{~sent,sent},blocked,data,valid,ready);
 evip_rx_reference recovered(pixel,reset,20'd6144,20'd27000,
   !reset && source_on && cycles%27000==0,clk,!reset,ref_ce,ref_valid);
 wire resync;
 evip_audio_engine #(.PRESERVE(0),.CAN_PAUSE(0)) engine(.clk(clk),.rst_n(!reset),.control(control),
   .sample_ce(ref_ce),.source_valid(ref_valid&&source_on),.sync_req(resync),.sync_ack(resync && ref_valid),
   .data(data),.valid(valid),.seq_id(0),.ready(ready),.pcm(pcm),.pcm_valid(pcm_valid),
   .pcm_ready(1'b1),.rate_id(rate),.tick(tick),.stream_on(active),.pixel_accept(active),
   .status(status),.missed_ticks(missed),.losses(losses));
 bit new_epoch=1;
 reg [23:0] next_word;
 always @(negedge clk) if(pcm_valid) begin
   if(rate!==2) $fatal(1,"wrong AUTO rate");
   if(pcm===0) begin
     zeros++;
     if(!source_on) new_epoch=1;
   end
   else begin
     if(pcm[47:24]!==~pcm[23:0] || (!new_epoch && pcm[23:0]!==next_word))
       $fatal(1,"ordering %h %d",pcm,next_word);
     if(new_epoch && (sent-pcm[23:0]>12)) $fatal(1,"stale PCM");
     next_word=pcm[23:0]+1'b1;
     new_epoch=0;
     played++;
   end
 end
 // The content-preserving source honors TREADY. It holds the same
 // beat over loss instead of continuing to inject physical RX packets.
 wire preserve_ready,preserve_valid;
 wire [47:0] preserved;
 wire preserve_req;
 reg [23:0] offered=0,received=0;
 always @(posedge clk) if(preserve_ready) offered<=offered+1'b1;
 always @(negedge clk) if(preserve_valid && preserved!==0) begin
   if(preserved!=={~received,received}) $fatal(1,"content reordered");
   received<=received+1'b1;
 end
 evip_audio_engine #(.PRESERVE(1),.CAN_PAUSE(1)) content(
   .clk(clk),.rst_n(!reset),.control(control),
   .sample_ce(ref_ce),.source_valid(ref_valid&&source_on),.sync_ack(1'b0),
   .data({~offered,offered}),.valid(1'b1),.seq_id(0),.ready(preserve_ready),
   .pcm(preserved),.pcm_valid(preserve_valid),.pcm_ready(1'b1),
   .stream_on(preserve_req),.pixel_accept(preserve_req));
 integer prior,prior_received;
 initial begin
   repeat(40) @(negedge pixel);
   reset=0;
   repeat(800000) @(negedge clk);
   if(played<105 || zeros>2 || !status[14]) $fatal(1,"initial %d zero %d",played,zeros);
   source_on=0;
   repeat(10000) @(negedge clk);
   if(!status[13] || !active || losses!=1) $fatal(1,"holdover %h",status);
   prior=played;prior_received=received;
   repeat(5010000) @(negedge clk);
   if(received!=prior_received || played!=prior || zeros<2400 || zeros>2412 || status[13] || !active)
     $fatal(1,"fallback %d %h",zeros,status);
   source_on=1;
   repeat(900000) @(negedge clk);
   if(received<prior_received+130 || played<prior+130 || resync || !status[14] || missed!==0) $fatal(1,"resume");
   control[15:9]=7'b0000010;
   repeat(100) @(negedge clk);
   if(active || status[16]) $fatal(1,"unsupported EDID rate");
   $display("FORWARD_PASS continuous=%d zeros=%d losses=%d",played,zeros,losses);
   $finish;
 end
endmodule
