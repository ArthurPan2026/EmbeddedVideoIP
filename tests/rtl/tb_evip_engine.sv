`timescale 1ns/1ps
module tb_evip_engine;
 bit clk,resetn;
 always #5 clk=!clk;
 logic [16:0] control;
 wire [47:0] pcm;
 wire ready,v,r,tick,on_req,ack,pv;
 wire [2:0] rate;
 wire [23:0] header;
 wire [55:0] sub,words[0:3];
 assign words[0]=sub;
 logic [47:0] expected[0:2047];
 integer k;
 wire [16:0] status;
 wire [31:0] missed,gaps;
 integer line=0,acrs,samples,beats;
 logic [23:0] idx;
 always @(posedge clk) begin
   line<=line==857 ? 0 : line+1;
   if(!resetn) idx<=1;
   else if(ready) idx<=idx+1;
 end
 evip_audio_engine #(.CLOCK_HZ(27000000)) eng(
  .clk(clk),.rst_n(resetn),.control(control),.sample_ce(1'b0),.source_valid(1'b0),
  .sync_ack(1'b0),.data({~idx,idx}),.seq_id(0),.valid(1'b1),.ready(ready),
  .pcm(pcm),.pcm_valid(v),.pcm_ready(r),.tick(tick),.rate_id(rate),
  .stream_on(on_req),.pixel_accept(ack),.status(status),.missed_ticks(missed),.gaps(gaps));
 hdmi_pcm_packet_source #(.ENABLE_HDMI_AUDIO(1),.MANAGED_AUDIO(1),
   .USE_VIDEO_PROFILE_CLOCKS(1),.USE_PACKET_PHASE_CREDIT(1)) dut(
   .pixel_clk(clk),.audio_pcm_clk(clk),.pixel_clock_hz(27000000),.h_total(16'd858),
   .video_vic(8'd2),.pixel_aresetn(resetn),.audio_pcm_aresetn(resetn),
   .hdmi_mode_active(1'b1),.vsync(1'b0),.line_prepare(line==0),.second_slot_window(line==44),
   .packet_active(1'b0),.packet_island_committed(pv),.audio_pcm_tdata(pcm),
   .audio_pcm_tvalid(v),.audio_pcm_tready(r),.hdmi_audio_enable(1'b1),.audio_mute(1'b0),
   .audio_gain_q15(17'd32768),.packet_ready(1'b1),.packet_valid(pv),
   .packet_header(header),.packet_sub0(sub),.packet_sub1(words[1]),.packet_sub2(words[2]),.packet_sub3(words[3]),.audio_ref_ce(tick),
   .audio_rate_id(rate),.audio_request(on_req),.audio_accept(ack));
 integer n[0:6]='{4096,6272,6144,12544,12288,25088,24576};
 integer hz[0:6]='{32000,44100,48000,88200,96000,176400,192000};
 integer i,j;
 wire [19:0] got_n={sub[35:32],sub[47:40],sub[55:48]};
 wire [19:0] got_cts={sub[11:8],sub[23:16],sub[31:24]};
 initial begin
   control=0;
   repeat(10) @(negedge clk);
   resetn=1;
   for(i=0;i<7;i++) begin
     control=17'h1ff40|(i<<3);
     repeat(80) begin
       @(negedge clk);
       if(v&&r) $fatal(1,"unaccounted beat in handoff");
     end
     if(status[16]!==1 || rate!==i[2:0]) $fatal(1,"handoff %d %h",i,status);
     acrs=0;samples=0;beats=0;
     for(j=0;j<162000;j++) begin
       @(negedge clk);
       if(v&&r) begin
         if(pcm[47:24]!==~pcm[23:0]) $fatal(1,"unexpected silence");
         expected[beats]=pcm;
         beats++;
       end
       if(pv&&header[7:0]==1) begin
         if(got_n!==n[i] || got_cts!==(i%2 ? 30000 : 27000))
           $fatal(1,"rate %d N=%d CTS=%d",i,got_n,got_cts);
         acrs++;
       end
       if(pv&&header[7:0]==2) for(k=0;k<4;k++) if(header[8+k]) begin
         if(samples>=beats || words[k][47:0]!==expected[samples])
           $fatal(1,"sample %d got %h expected %h",samples,words[k][47:0],expected[samples]);
         samples++;
       end
       if(j>=161999 && samples!=beats && j<164000) begin
         // Extend the window until the last packet containing its tail.
         for(k=0;k<1800 && samples<beats;k++) begin
           @(negedge clk);
           if(pv&&header[7:0]==2) for(integer q=0;q<4;q++)
             if(header[8+q] && samples<beats) begin
               if(words[q][47:0]!==expected[samples]) $fatal(1,"tail mismatch");
               samples++;
             end
         end
       end
     end
     $display("rate %d acr %d samples %d beats %d gaps %d missed %d",i,acrs,samples,beats,gaps,missed);
     if(acrs<4 || beats<hz[i]*6/1000-1 || samples!=beats || gaps!==0 || missed!==0)
       $fatal(1,"stream accounting");
   end
   control=0;
   repeat(2000) @(negedge clk);
   if(ack!==0 || status[16]!==0) $fatal(1,"stop");
   $display("TEST_PASS managed seven rates");
   $finish;
 end
endmodule
