`timescale 1ns/1ps
module tb_evip_rx;
 tb_evip_edid_rom #(.STANDALONE(0)) edid_variants();
 reg clk=0,rst=1,scl=1,drive=0,commit=0,we=0;
 reg [7:0] address=0,wd=0;
 wire low,hpd,reject,busy;
 wire sda=!drive&&!low;
 wire [7:0] active,shadow;
 wire [31:0] reads;
 always #5 clk=!clk;
 evip_rx_edid #(.HPD_CYCLES(120)) edid(clk,!rst,scl,sda,low,hpd,address,wd,we,commit,1'b0,
  address,active,shadow,reject,busy,reads);
 task automatic start_bus;
  drive=0;#200;scl=1;#200;drive=1;#200;scl=0;#200;
 endtask
 task automatic send_byte(input [7:0] d);
  for(integer i=7;i>=0;i--) begin drive=!d[i];#200;scl=1;#200;scl=0;#200;end
  drive=0;#200;scl=1;#100;if(sda) $fatal(1,"NACK %x",d);#100;scl=0;#200;
 endtask
 task automatic read_byte(output reg [7:0] d,input bit last);
  for(integer i=7;i>=0;i--) begin #200;scl=1;#100;d[i]=sda;#100;scl=0;#200;end
  drive=!last;#200;scl=1;#200;scl=0;#200;drive=0;
 endtask
 reg [7:0] r,sum;
 reg [9:0] c0,c1,c2;
 wire de,hs,vs,hdmi,mute,pv;
 wire [23:0] rgb,info;
 wire [19:0] n,cts;
 wire [31:0] avi,packets,errors,corrected;
 wire [47:0] pcm;
 wire [1:0] yq;
 wire acr_update;
 evip_rx_decode dec(clk,rst,c0,c1,c2,de,hs,vs,hdmi,mute,rgb,pcm,pv,n,cts,avi,packets,errors,corrected,info,yq,acr_update);
 function automatic [9:0] enc(input [3:0] x);
   case(x)
    4'h0: enc=10'b1010011100;
    4'h1: enc=10'b1001100011;
    4'h2: enc=10'b1011100100;
    4'h3: enc=10'b1011100010;
    4'h4: enc=10'b0101110001;
    4'h5: enc=10'b0100011110;
    4'h6: enc=10'b0110001110;
    4'h7: enc=10'b0100111100;
    4'h8: enc=10'b1011001100;
    4'h9: enc=10'b0100111001;
    4'hA: enc=10'b0110011100;
    4'hB: enc=10'b1011000110;
    4'hC: enc=10'b1010001110;
    4'hD: enc=10'b1001110001;
    4'hE: enc=10'b0101100011;
    4'hF: enc=10'b1011000011;
   endcase
 endfunction
 function automatic [63:0] code(input [55:0] d,input integer len);
   reg [63:0] div;
   div=d;
   for(integer i=0;i<len;i++) if(div[i]) div=div^(64'h107<<i);
   code=d|div;
 endfunction
 task automatic symbol(input [9:0] x,y,z);
   @(negedge clk);c0=x;c1=y;c2=z;
 endtask
 task automatic packet(input [23:0] h,input [55:0] body,input [63:0] damage);
   reg [63:0] b,a;
   b=code(body,56)^damage;a=code(h,24);
   repeat(12) symbol('h354,'hab,'hab);
   repeat(2) symbol(enc(12),'h133,'h133);
   for(integer i=0;i<32;i++) begin
     // InfoFrames (AVI 0x82 and Audio 0x84) zero subpackets 1..3 when PB7..PB27 are zero,
     // whereas duplicating subpacket 0 into subpacket 1 would corrupt Audio PB7..PB10 checksum bytes.
     if(h[7:0]==8'h82 || h[7:0]==8'h84)
       symbol(enc({i!=0,a[i],2'b00}),enc({3'b0,b[i*2]}),enc({3'b0,b[i*2+1]}));
     else
       symbol(enc({i!=0,a[i],2'b00}),enc({4{b[i*2]}}),enc({4{b[i*2+1]}}));
   end
   repeat(2) symbol(enc(12),'h133,'h133);
   repeat(10) symbol('h354,'h354,'h354);
 endtask
 // Send raw 32-bit header and four 64-bit subpacket codewords via temporaries
 // so indexed bit-select arguments evaluate cleanly in XSim.
 task automatic packet_raw(input [31:0] hdr_word,input [63:0] b0,b1,b2,b3);
   repeat(12) symbol('h354,'hab,'hab);
   repeat(2) symbol(enc(12),'h133,'h133);
   for(integer b=0;b<32;b++) begin
     reg [9:0] sx,sy,sz;
     sx=enc({b!=0,hdr_word[b],2'b00});
     sy=enc({b3[b*2],b2[b*2],b1[b*2],b0[b*2]});
     sz=enc({b3[b*2+1],b2[b*2+1],b1[b*2+1],b0[b*2+1]});
     symbol(sx,sy,sz);
   end
   repeat(2) symbol(enc(12),'h133,'h133);
   repeat(10) symbol('h354,'h354,'h354);
 endtask
 integer samples=0;
integer errors_before_masks=0;
integer errors_expected=0;
integer before_flat_samples=0;
integer packets_before=0;
 bit rate_test=0;
 bit packet_mask_test=0;
bit channel_flag_test=0;
reg [47:0] expected_channels=0;
 integer checked_pcm=0;
 task automatic pcm_rate(input integer fs,input reg [19:0] nn,cc);
   integer origin,arrival,delay_cycles;
   reg [23:0] left,right;
   reg [55:0] payload;
   rate_test=1;checked_pcm=0;
   packet(24'h000001,{nn[7:0],nn[15:8],4'b0,nn[19:16],
                         cc[7:0],cc[15:8],4'b0,cc[19:16],8'b0},0);
   if(n!==nn||cts!==cc) $fatal(1,"ACR at %d",fs);
   origin=$time;
   // At 27 MHz one 480p line is 858 ticks. Toggle between zero and
   // peak lateness in groups of four consecutive stereo samples.
   for(integer j=0;j<192;j++) begin
     arrival=(64'd27000000*j)/fs;
     if(fs==48000 && j%8>=4) arrival=arrival+1420;
     if(fs==48000 && j%8<4 && j>0) arrival=arrival+((j%8==0)?950:(j%8==1)?480:(j%8==2)?10:0);
     delay_cycles=arrival-($time-origin)/10;
     if(delay_cycles<0) $fatal(1,"Overlapping islands");
     repeat(delay_cycles) symbol('h354,'h354,'h354);
     left=j+1;right=~left;
     payload={^right,3'b000,^left,3'b000,right,left};
     packet(24'h000102,payload,0);
   end
   repeat(4) @(negedge clk);
   if(checked_pcm!=192 || errors!=6) $fatal(1,"Rate %d samples %d errors %d",fs,checked_pcm,errors);
   $display("RX PCM %d Hz N=%d CTS=%d stereo=%d",fs,nn,cc,checked_pcm);
   rate_test=0;
 endtask
 always @(posedge clk) if(pv) begin
   samples<=samples+1;
   if(rate_test) begin
     if(pcm[23:0]!==24'(checked_pcm+1) || pcm[47:24]!==~pcm[23:0])
       $fatal(1,"PCM sequence %d %h",checked_pcm,pcm);
     checked_pcm<=checked_pcm+1;
   end else if(packet_mask_test) begin
     if(pcm!==48'd0) $fatal(1,"flat sample was not silenced %h",pcm);
   end else if(channel_flag_test) begin
     if(pcm!==expected_channels) $fatal(1,"per-channel invalid/parity handling %h expected %h",pcm,expected_channels);
   end else if(pcm!==48'h000002000001) $fatal(1,"PCM %h",pcm);
 end
 initial begin
   c0='h354;c1='h354;c2='h354;
   #200;rst=0;#200;
   repeat(12) symbol('h354,'h354,'h354);
   symbol('h100,'h1ff,'h101);
   @(negedge clk);
   if(!de || hdmi || rgb!==24'h030001) $fatal(1,"DVI first pixel");
   repeat(12) symbol('h354,'h354,'h354);
   packet(24'h000001,56'h0018000a220100,0);
   if(n!==6144||cts!==74250) $fatal(1,"ACR %d %d pre=%d p=%d errors=%d hdmi=%d",n,cts,dec.pre,packets,errors,hdmi);
   packet(24'h000001,56'h00200000000000,0);
   if(n!==8192||cts!==74250) $fatal(1,"zero CTS must retain CTS and accept the new N");
   // Invalid N=0 must not overwrite the previously locked N.
   packet(24'h000001,56'h00000000000000,0);
   if(n!==8192||cts!==74250) $fatal(1,"zero N must not overwrite existing N");
   packet(24'h000001,56'h00000051620000,0);
   if(n!==8192||cts!==74250) $fatal(1,"invalid N must not partially update CTS");
   packet(24'h000001,56'h0018000a220100,0);
   if(n!==6144||cts!==74250) $fatal(1,"ACR restore");
   // Verify BCH single-bit correction across all 32 header bits and all 4 subpackets (4 x 64 bits).
   for(integer i=0;i<32;i++) begin
     reg [63:0] hdr_word, body_code;
     hdr_word=code(24'h000001,24)^(32'd1<<i);
     body_code=code(56'h00100050460000,56);
     packet_raw(hdr_word[31:0],body_code,body_code,body_code,body_code);
     if(n!==4096 || cts!==18000 || errors!=0) $fatal(1,"Header BCH single-bit failed at bit %0d",i);
   end
   for(integer sp=0;sp<4;sp++) begin
     for(integer i=0;i<64;i++) begin
       reg [63:0] body_code[0:3];
       reg [63:0] hdr_code;
       hdr_code=code(24'h000001,24);
       for(integer k=0;k<4;k++)
         body_code[k]=code(56'h0018000a220100,56)^((k==sp)?(64'd1<<i):64'd0);
       packet_raw(hdr_code[31:0],body_code[0],body_code[1],body_code[2],body_code[3]);
       if(n!==6144 || cts!==74250 || errors!=0) $fatal(1,"Subpacket %0d BCH single-bit failed at bit %0d",sp,i);
     end
   end
   // Restore corrected counter tracking and verify uncorrectable 2-bit header error is rejected.
   begin
     reg [31:0] hdr_before_err;
     hdr_before_err=errors;
     begin
       reg [63:0] hdr_word, body_code;
       hdr_word=code(24'h000001,24)^32'h3;
       body_code=code(56'h00100050460000,56);
       packet_raw(hdr_word[31:0],body_code,body_code,body_code,body_code);
     end
     if(errors!=hdr_before_err+1 || n!==6144) $fatal(1,"2-bit header error escaped");
   end
   packet(24'h000f02,56'h88000002000001,64'h1000);
   if(samples!=4||corrected!=1+32+4*64) $fatal(1,"BCH / PCM corrected=%0d",corrected);
   packet(24'h000f02,56'h88000002000001,3);
   if(errors!=2||samples!=4) $fatal(1,"damaged packet escaped");
   for(integer i=0;i<64;i++) begin
     packet(24'h000001,56'h0018000a220100,64'd1<<i);
     if(n!==6144 || cts!==74250 || corrected!=i+2+32+4*64 || errors!=2) $fatal(1,"BCH position %d",i);
   end
   // Fs=48 kHz, 27 MHz TMDS, N=4096/20480 gives CTS=18000/90000.
   packet(24'h000001,56'h00100050460000,0);
   if(n!=4096 || cts!=18000) $fatal(1,"min N");
   packet(24'h000001,56'h005000905f0100,0);
   if(n!=20480 || cts!=90000) $fatal(1,"max N");
   packet(24'h000003,1,0);
   if(!mute) $fatal(1,"Set_AVMUTE");
   // Simultaneous Set_AVMUTE and Clear_AVMUTE is illegal per HDMI 1.4b 5.3.6; keep mute latched.
   packet(24'h000003,17,0);
   if(!mute) $fatal(1,"simultaneous Set/Clear_AVMUTE cleared mute");
   packet(24'h000f02,56'h88000002000001,0);
   if(samples!=4) $fatal(1,"mute leaked");
   packet(24'h000003,16,0);
   if(mute) $fatal(1,"Clear_AVMUTE");
   packet(24'h000003,17,0);
   if(mute) $fatal(1,"simultaneous Set/Clear_AVMUTE asserted mute");
   // Mismatched preamble negative tests: 8 video preamble cycles before a DI guard band,
   // and a 4+4 mixed preamble, must not enter a data island (check packets unchanged).
   packets_before=packets;
   repeat(12) symbol('h354,'hab,'h354);
   repeat(2) symbol(enc(12),'h133,'h133);
   for(integer i=0;i<32;i++) symbol(enc(0),enc(0),enc(0));
   repeat(2) symbol(enc(12),'h133,'h133);
   repeat(12) symbol('h354,'h354,'h354);
   if(errors!=2 || packets!=packets_before) $fatal(1,"video preamble erroneously entered data island");
   repeat(4) symbol('h354,'hab,'h354);
   repeat(4) symbol('h354,'hab,'hab);
   repeat(2) symbol(enc(12),'h133,'h133);
   for(integer i=0;i<32;i++) symbol(enc(0),enc(0),enc(0));
   repeat(12) symbol('h354,'h354,'h354);
   if(errors!=2 || packets!=packets_before) $fatal(1,"mixed preamble erroneously entered data island");
   packet(24'h000000,56'hffffffffffffff,0);
   packet(24'h000005,0,0);
   if(mute||n!=20480||errors!=2) $fatal(1,"unhandled packet disturbed state");
   // PB0 balances header 82 02 0d and the first four data bytes.
   packet(24'h0d0282,56'h0000100000203f,0);
   if(avi!==32'h10000020 || errors!=2) $fatal(1,"AVI 422 %h %d",avi,errors);
   packet(24'h0d0282,56'h0000100000401f,0);
   if(avi!==32'h10000040 || errors!=2) $fatal(1,"AVI 444 %h %d",avi,errors);
   packet(24'h0d0282,56'h0000100000203e,0);
   if(avi!==32'h10000040 || errors!=3) $fatal(1,"corrupt AVI accepted");
   // Wrong AVI InfoFrame length (12 != 13) and wrong Audio InfoFrame length (9 != 10) / bad checksum must fail.
   packet(24'h0c0282,56'h00001000002040,0);
   if(avi!==32'h10000040 || errors!=4) $fatal(1,"bad AVI length accepted");
   packet(24'h090184,56'h00000000000171,0);
   if(errors!=5) $fatal(1,"bad Audio InfoFrame length accepted");
   packet(24'h0a0184,56'h00000000000171,0);
   if(errors!=6) $fatal(1,"bad Audio InfoFrame checksum accepted");
   packet(24'h0a0184,56'h00000000000170,0);
   if(errors!=6 || info!==24'h000001) $fatal(1,"valid Audio InfoFrame rejected");
   repeat(12) symbol('h354,'hab,'h354);
   repeat(2) symbol('h2cc,'h133,'h2cc);
   symbol('h100,'h1ff,'h101);@(negedge clk);
   if(!de||rgb!==24'h030001) $fatal(1,"TMDS %h",rgb);
   pcm_rate(32000,4096,27000);
   pcm_rate(44100,6272,30000);
   pcm_rate(48000,6144,27000);
   pcm_rate(88200,12544,30000);
   pcm_rate(96000,12288,27000);
   pcm_rate(176400,25088,30000);
   pcm_rate(192000,24576,27000);
   packet_mask_test=1;
   errors_before_masks=errors;
   errors_expected=errors;
   for(integer mask=0;mask<16;mask++) begin
     if(mask==0 || mask==1 || mask==3 || mask==7 || mask==15) begin
       integer before_samples;
       before_samples=samples;
       packet(24'h000002|(mask<<8)|(mask<<16),56'hffffffffffffff,0);
       repeat(2) @(posedge clk);
       if(errors!=errors_expected || samples!=before_samples+$countones(mask))
         $fatal(1,"valid Layout 0 sample_present=%b samples=%d errors=%d",mask,samples,errors);
     end else begin
       integer before_samples,before_errors;
       before_samples=samples;before_errors=errors;
       packet(24'h000002|(mask<<8)|(mask<<16),56'hffffffffffffff,0);
       repeat(2) @(posedge clk);
       if(errors!=before_errors+1 || samples!=before_samples)
         $fatal(1,"invalid Layout 0 sample_present=%b accepted",mask);
       errors_expected=errors_expected+1;
     end
   end
   before_flat_samples=samples;
   // Verify sample_flat=1 silences PCM without spurious parity errors even on odd-weight payload.
   packet(24'h010102,56'h00000000000001,0);
   repeat(2) @(posedge clk);
   if(errors!=errors_expected || samples!=before_flat_samples+1)
     $fatal(1,"sample_flat odd-ones payload triggered spurious parity error");
   packet_mask_test=0;
   channel_flag_test=1;
   // Left invalid (VL=1, PL=0 -> valid even parity); right valid (VR=0, PR=1).
   expected_channels=48'h020000000000;
   packet(24'h000102,56'h81020000000001,0);
   repeat(2) @(posedge clk);
   // Right invalid (VR=1, PR=0 -> valid even parity); left valid (VL=0, PL=1).
   expected_channels=48'h000000000001;
   packet(24'h000102,56'h18020000000001,0);
   repeat(2) @(posedge clk);
   // Left parity error (VL=0, PL=0); right valid (VR=0, PR=1).
   expected_channels=48'h020000000000;
   packet(24'h000102,56'h80020000000001,0);
   repeat(2) @(posedge clk);
   // Right parity error (VR=0, PR=0); left valid (VL=0, PL=1).
   expected_channels=48'h000000000001;
   packet(24'h000102,56'h08020000000001,0);
   repeat(2) @(posedge clk);
   if(errors!=errors_expected+2) $fatal(1,"single-channel parity error accounting errors=%0d expected=%0d",errors,errors_expected+2);
   channel_flag_test=0;
   start_bus();send_byte(8'ha0);send_byte(0);start_bus();send_byte(8'ha1);
   sum=0;
   for(integer i=0;i<256;i++) begin
     address=i;read_byte(r,i==255);
     if(r!==active) $fatal(1,"EDID mismatch %d %x %x",i,r,active);
     if(i>=54 && i<72 && r!==8'(144'h1e0000110ee000452c58402d387118803a02 >> (8*(i-54))))
       $fatal(1,"DDC preferred timing byte %d",i);
     if(i==133 && r!==8'h90) $fatal(1,"native SVD");
     sum=sum+r;if(i%128==127 && sum!=0) $fatal(1,"checksum");
   end
   drive=1;#200;scl=1;#200;drive=0;#200;
   address=0;wd=1;we=1;#10;we=0;commit=1;#10;commit=0;#3000;
   if(!reject||!hpd||active!=0) $fatal(1,"invalid EDID accepted");
   wd=0;we=1;#10;we=0;commit=1;#10;commit=0;#2700;
   if(hpd||reject) $fatal(1,"HPD did not pulse");
   #1500;if(!hpd||busy||reads!=256) $fatal(1,"HPD recovery");
   // E-DDC segment pointer 0x60 check: segment 0 must ACK; segment 1 (>256B ROM) must NACK.
   start_bus();send_byte(8'h60);send_byte(8'h00);
   start_bus();send_byte(8'ha0);send_byte(8'h80);start_bus();send_byte(8'ha1);
   address=128;read_byte(r,1);
   if(r!==active) $fatal(1,"E-DDC segment 0 read mismatch");
   drive=1;#200;scl=1;#200;drive=0;#200;
   start_bus();send_byte(8'h60);
   for(integer i=7;i>=0;i--) begin drive=!(i==0);#200;scl=1;#200;scl=0;#200;end
   drive=0;#200;scl=1;#100;if(!sda) $fatal(1,"segment 1 must NACK on 2-block EDID");#100;scl=0;#200;
   drive=1;#200;scl=1;#200;drive=0;#200;
   // Verify valid EDID commit during an active I2C read waits until STOP before switching banks.
   address=0;wd=0;we=1;#10;we=0;
   start_bus();send_byte(8'ha0);send_byte(8'h00);start_bus();send_byte(8'ha1);
   commit=1;#10;commit=0;#4200;
   if(hpd || !busy) $fatal(1,"bank switched while DDC bus still active");
   read_byte(r,1);
   if(r!==8'h00 || reads!=258) $fatal(1,"in-flight DDC byte corrupted");
   drive=1;#200;scl=1;#200;drive=0;#200;
   #100;if(!hpd || busy) $fatal(1,"HPD recovery after deferred bank switch");
   $display("PASS 64 BCH bits, AVMUTE, N bounds, Null, ISRC, RX video, ACR, PCM, correctable + uncorrectable BCH, DDC 256 bytes, HPD");$finish;
 end
endmodule
