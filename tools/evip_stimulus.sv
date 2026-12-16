`timescale 1ns/1ps
// 480p 27 MHz. HDMI 1.4b CTS 8-16, 8-21 and 8-22.
// 750 lines carry 1144 stereo samples. Phase is in half pixel periods.
package evip_tone;
 function automatic [23:0] sine(input [5:0] i);
   case(i)
     0: sine=24'h000000;
     1: sine=24'h01abb5;
     2: sine=24'h035019;
     3: sine=24'h04e5fa;
     4: sine=24'h066666;
     5: sine=24'h07caca;
     6: sine=24'h090d0c;
     7: sine=24'h0a27a9;
     8: sine=24'h0b15cb;
     9: sine=24'h0bd35e;
     10: sine=24'h0c5d25;
     11: sine=24'h0cb0c4;
     12: sine=24'h0ccccd;
     13: sine=24'h0cb0c4;
     14: sine=24'h0c5d25;
     15: sine=24'h0bd35e;
     16: sine=24'h0b15cb;
     17: sine=24'h0a27a9;
     18: sine=24'h090d0c;
     19: sine=24'h07caca;
     20: sine=24'h066666;
     21: sine=24'h04e5fa;
     22: sine=24'h035019;
     23: sine=24'h01abb5;
     24: sine=24'h000000;
     25: sine=24'hfe544b;
     26: sine=24'hfcafe7;
     27: sine=24'hfb1a06;
     28: sine=24'hf9999a;
     29: sine=24'hf83536;
     30: sine=24'hf6f2f4;
     31: sine=24'hf5d857;
     32: sine=24'hf4ea35;
     33: sine=24'hf42ca2;
     34: sine=24'hf3a2db;
     35: sine=24'hf34f3c;
     36: sine=24'hf33333;
     37: sine=24'hf34f3c;
     38: sine=24'hf3a2db;
     39: sine=24'hf42ca2;
     40: sine=24'hf4ea35;
     41: sine=24'hf5d857;
     42: sine=24'hf6f2f4;
     43: sine=24'hf83536;
     44: sine=24'hf9999a;
     45: sine=24'hfb1a06;
     46: sine=24'hfcafe7;
     47: sine=24'hfe544b;
     default: sine=0;
   endcase
 endfunction
endpackage

module evip_stimulus(input wire pix,run,input wire [1:0] mode,
 input wire [11:0] x,y,input wire hs,vs,
 output reg [1:0] kind,output reg [29:0] extra);
 function automatic [63:0] ecc(input [55:0] bits,input integer n);
   reg [63:0] tmp;
   tmp=bits;
   for(integer i=0;i<n;i++) if(tmp[i]) tmp=tmp^(64'h107<<i);
   ecc=tmp|bits;
 endfunction
 // Move one burst early and one late, retaining the exact mean rate.
 // Peak-to-peak residual in pixel clocks is 858 - (-1983) = 2841.
 function automatic integer upto(input integer i,input bit stress);
   if(i<0) upto=0;
   else if(!stress) upto=(i+1)*572/375;
   else case(i)
     0: upto=0;
     373: upto=571;
     374,375: upto=575;
     default: upto=i*572/375+2;
   endcase
 endfunction
 wire [2:0] counts[0:749],normal[0:749];
 for(genvar j=0;j<750;j++) begin
   assign counts[j]=upto(j,1)-upto(j-1,1);
   assign normal[j]=upto(j,0)-upto(j-1,0);
 end
 reg [9:0] line_no;
 reg [7:0] first;
 wire [2:0] count=mode==0?counts[line_no]:normal[line_no];
 wire [8:0] plus_count=first+count;
 always @(posedge pix) begin
   if(!run) begin first<=0;line_no<=0;end
   else if(x==857) begin
     first<=plus_count>=192?plus_count-192:plus_count;
     line_no<=line_no==749?0:line_no+1;
   end
 end
 wire [47:0] stereo[0:3];
 wire [55:0] audio[0:3];
 wire [23:0] audio_header;
 for(genvar k=0;k<4;k++) begin
   wire [23:0] sample=evip_tone::sine((first+k)%48);
   assign stereo[k]={sample,sample};
 end
 hdmi_audio_sample_packet encoder(stereo,count,4'd0,first,audio_header,audio);
 wire [19:0] n=mode==3?4096:mode==1?20480:6144;
 wire [19:0] cts=mode==3?18000:mode==1?90000:27000;
 wire [55:0] acr={n[7:0],n[15:8],4'b0,n[19:16],cts[7:0],cts[15:8],4'b0,cts[19:16],8'b0};
 // Prepare the next line's two slots well before the leading guard.
 reg [31:0] ah,bh,mh;
 reg [63:0] ab[0:3],bb,mb[0:3];
 reg [23:0] header;
 reg [223:0] body;
 // SPD uses ASCII vendor and product, source type 0 (unknown).
 function automatic [223:0] info(input [23:0] h,input [215:0] content);
   reg [7:0] sum;
   sum=h[7:0]+h[15:8]+h[23:16];
   for(integer i=0;i<27;i++) sum=sum+content[8*i+:8];
   info={content,8'(-sum)};
 endfunction
 always @* begin
   header=0;body=0;
   case(y)
     481: header=24'h000003;
     482: begin header=24'h030181;body=info(header,24'h000c03);end
     483: begin header=24'h0d0282;body=info(header,32'h02001000);end
     484: begin header=24'h190183;body=info(header,200'h00202020202065727574786966205354432020202050495645);end
     485: begin header=24'h0a0184;body=info(header,1);end
     486: begin header=24'h0a0185;body=info(header,0);end
     default: ;
   endcase
 end
 always @(posedge pix) begin
   ah<=count==0?0:ecc(audio_header,24);
   bh<=y[3:0]==0?ecc(1,24):0;
   bb<=y[3:0]==0?ecc(acr,56):0;
   mh<=ecc(header,24);
   for(integer i=0;i<4;i++) begin
     ab[i]<=count>i?ecc(audio[i],56):0;
     mb[i]<=ecc(body[i*56+:56],56);
   end
 end
 wire meta=y>=480 && y<=486 && x<200;
 wire [11:0] start=meta?96:736;
 wire [11:0] finish=meta?128:800;
 wire second=!meta && x>=768;
 wire [31:0] head=meta?mh:second?bh:ah;
 wire [4:0] idx=x[4:0];
 wire [3:0] lo,hi;
 for(genvar a=0;a<4;a++) begin
   wire [63:0] sub=meta?mb[a]:second?bb:ab[a];
   assign lo[a]=sub[{idx,1'b0}];
   assign hi[a]=sub[{idx,1'b1}];
 end
 wire [9:0] t0,t1,t2,gb;
 hdmi_terc4_encoder e0({x!=start,head[idx],vs,hs},t0);
 hdmi_terc4_encoder e1(lo,t1);
 hdmi_terc4_encoder e2(hi,t2);
 hdmi_terc4_encoder eg({2'b11,vs,hs},gb);
 always @* begin
   kind=0;extra=0;
   if(x>=start-10 && x<start-2) begin kind=1;extra={10'h0ab,10'h0ab,10'd0};end
   if((x>=start-2 && x<start)||(x>=finish && x<finish+2)) begin kind=2;extra={10'h133,10'h133,gb};end
   if(x>=start && x<finish) begin kind=2;extra={t2,t1,t0};end
 end
endmodule
