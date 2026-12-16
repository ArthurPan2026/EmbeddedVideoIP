// Check the registered OSERDES input against an absolute frame coordinate.
`timescale 1ns/1ps
module tb_evip_dense;
 bit clk=0,enable=0;
 always #5 clk=!clk;
 bit [11:0] x=0,y=0;
 wire active;
 evip_reference #(.DENSE(1)) src(2'd0,4'd0,clk,clk,clk,enable,1'b0,1'b0,x,y,24'habcdef,active,,,,);
 wire [29:0] bus=src.drive;
 wire [31:0] errors,packets,repairs,avi;
 evip_rx_decode dec(.clk(clk),.rst(!active),.c0(bus[9:0]),.c1(bus[19:10]),.c2(bus[29:20]),
   .avi(avi),.errors(errors),.packets(packets),.corrected(repairs));
 integer px,py,offset,len,pos,islands=0,avis=0;
 always @(negedge clk) if(active && dec.packet_done) begin
   if(dec.header[7:0]==8'h82) avis++;
   else if(dec.header[7:0]!==0) $fatal(1,"unexpected packet");
 end
 initial begin
   repeat(8) @(negedge clk);
   enable=1;wait(active);
   for(integer t=0;t<420020;t++) begin
     @(negedge clk);
     x=t%800;y=(t/800)%525;
     if(t>=4 && t<420004) begin
       px=(t-4)%800;py=(t-4)/800;
       if(px>=640 || py>=480) begin
         offset=py<480?px-640:t-4-479*800-640;
         len=py<479?160:36160;
         pos=(offset+143)%144;
         if(offset>=len-2) begin
           if(bus!=={10'h2cc,10'h133,10'h2cc}) $fatal(1,"video guard");
         end else if(offset>=len-10) begin
           if(bus[29:10]!=={10'h354,10'h0ab}) $fatal(1,"video preamble");
         end else if(offset==0 || offset>=len-15 || pos<4) begin
           if(bus[29:10]!=={2{10'h354}}) $fatal(1,"control %d,%d %h",px,py,bus);
         end else if(pos<12) begin
           if(bus[29:10]!=={2{10'h0ab}}) $fatal(1,"island preamble");
           if(pos==4) islands++;
         end else if(pos<14 || pos>=142) begin
           if(bus[29:10]!=={2{10'h133}}) $fatal(1,"island guard");
         end
       end
     end
   end
   if(errors!==0 || repairs!==0 || packets!==2920 || islands!=730 || avis!=1 || avi!==32'h01001000)
     $fatal(1,"islands=%d packets=%d avis=%d avi=%h errors=%d repairs=%d",islands,packets,avis,avi,errors,repairs);
   $display("DENSE_PASS islands=730 packets=2920 AVI=1");
   $finish;
 end
endmodule
