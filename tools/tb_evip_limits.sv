`timescale 1ns/1ps
// Decode the exact registered parallel bus at the input to the OSERDES.
module tb_evip_limits;
 bit clk=0,enable=0;
 always #5 clk=!clk;
 bit [11:0] x=0,y=0;
 bit [1:0] mode=3;
 wire active;
 evip_reference refsrc(mode,4'd0,clk,clk,clk,enable,1'b0,1'b0,x,y,24'habcdef,active,,,,);
 wire [29:0] bus=refsrc.drive;
 wire [47:0] pcm;
 wire pv;
 wire [19:0] n,cts;
 wire [31:0] errors,packets,repairs,avi;
 wire [23:0] info;
 evip_rx_decode dec(.clk(clk),.rst(!active),.c0(bus[9:0]),.c1(bus[19:10]),.c2(bus[29:20]),
   .pcm(pcm),.pcm_valid(pv),.n(n),.cts(cts),.avi(avi),.errors(errors),
   .packets(packets),.corrected(repairs),.audio_info(info));
 integer samples,lo,hi,cycles,seen,slot,delta;
 integer tone;
 always @(negedge clk) if(active) begin
   cycles++;
   if(dec.packet_done) begin
     case(dec.header[7:0])
       0:seen|=1;
       3:if(dec.sub[0][4:0]==0) seen|=2;
       'h81:if(dec.header[23:8]=='h0301 && dec.sub[0][31:8]==24'h000c03) seen|=4;
       'h82:seen|=8;
       'h83:seen|=16;
       'h84:seen|=32;
       'h85:seen|=64;
       2:begin
         for(integer i=0;i<4;i++) if(dec.header[8+i]) begin
           delta=cycles*2-slot*1125;
           if(delta<lo)lo=delta;
           if(delta>hi)hi=delta;
           if(dec.header[20+i] !== (slot%192==0)) $fatal(1,"IEC marker");
           slot++;
         end
       end
       1:;
       default:$fatal(1,"packet type");
     endcase
   end
   if(pv) begin
     tone=$rtoi(838860.7*$sin(6.283185307179586*(samples%48)/48.0)+(samples%48<24?0.5:-0.5));
     if(pcm!=={2{tone[23:0]}}) $fatal(1,"sine %d %h %h",samples,pcm,tone);
     samples++;
   end
 end
 task automatic probe(input [1:0] code,input integer nn,cc);
   enable=0;mode=code;x=0;y=0;
   repeat(8) @(negedge clk);
   samples=0;slot=0;cycles=0;seen=0;lo=999999;hi=-999999;
   enable=1;wait(active);
   for(integer j=0;j<750;j++) for(integer i=0;i<858;i++) begin
     @(negedge clk);x=i;y=j%525;
   end
   @(negedge clk);
   if(errors!==0 || repairs!==0 || avi!==32'h02001000 || n!==nn || cts!==cc ||
      info!==1 || seen!=127 || samples!=1144 || slot!=1144 || packets!==1507)
      $fatal(1,"mode=%d n=%d cts=%d mask=%h PCM=%d count=%d errors=%d",code,n,cts,seen,samples,packets,errors);
   if(hi-lo>5682 || (code==0 && hi-lo!=5682)) $fatal(1,"jitter span %d",hi-lo);
   $display("LIMIT_WINDOW mode=%d N=%d CTS=%d PCM=%d packets=%d span_half_ticks=%d",code,n,cts,samples,packets,hi-lo);
 endtask
 initial begin
   probe(3,4096,18000);probe(1,20480,90000);probe(0,6144,27000);
   $display("LIMITS_PASS");
   $finish;
 end
endmodule
