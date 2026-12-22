`timescale 1ns/1ps
// JTAG-only loopback fixture. Independent TX source and RX sampling.
module evip_loopback #(parameter SD_DVI=0, REFERENCE=0, HD50=0, YCC_TEST=0, COLORS=0, parameter integer AUDIO_HZ=48_000)(
 input wire sys, input wire rxp,rxn,input wire [2:0] dp,dn,
 output wire txp,txn,output wire [2:0] op,on, input wire tx_hpd, input wire ddc_scl, inout wire ddc_sda,
`ifdef EVIP_DDC_PROBE
 inout wire tx_scl, tx_sda,
`endif
 output wire rx_hpd);
`ifdef EVIP_STRESS
 localparam STRESS=1;
`else
 localparam STRESS=0;
`endif
`ifdef EVIP_DENSE
 localparam DENSE=1;
`else
 localparam DENSE=0;
`endif
 wire sys_in,fb,a,b,c,aclk,ref50,ref200,ready;
 IBUF ib(.I(sys),.O(sys_in));
 PLLE2_BASE #(.CLKIN1_PERIOD(8.0),.CLKFBOUT_MULT(8),.CLKOUT0_DIVIDE(10),.CLKOUT1_DIVIDE(20),
  .CLKOUT2_DIVIDE(5)) system_pll(.CLKIN1(sys_in),.CLKFBIN(fb),.CLKFBOUT(fb),.CLKOUT0(a),
  .CLKOUT1(b),.CLKOUT2(c),.LOCKED(ready),.RST(1'b0),.PWRDWN(1'b0));
 BUFG ba(.I(a),.O(aclk));
 BUFG bb(.I(b),.O(ref50));
 BUFG bc(.I(c),.O(ref200));
 wire pix,fast,slow,monitor,txlock,run_tx;
 reg tx_enable=0;
 wire mode_dr,mode_shift,mode_tdi;
 reg [3:0] request=3;
 BSCANE2 #(.JTAG_CHAIN(2)) user2(.TDO(request[0]),.DRCK(mode_dr),.SHIFT(mode_shift),.TDI(mode_tdi));
 reg [14:0] command=0;
 always @(posedge mode_dr) if(mode_shift) begin
   command<={mode_tdi,command[14:1]};
   if(COLORS) begin
     if(command[11:0]==12'h3a6 && {mode_tdi,command[14:12]}<12)
       request<={mode_tdi,command[14:12]};
   end else if(SD_DVI || REFERENCE) begin
     if(command[13:0]==14'h13a6) request<={2'b00,mode_tdi,command[14]};
   end else if(command[11:0]==12'h3a6 && {mode_tdi,command[14:12]}<=8)
     request<={mode_tdi,command[14:12]};
 end
 (* ASYNC_REG="TRUE" *) reg [3:0] mode_meta=3,mode_sample=3,tx_meta=3,tx_sync=3,check_meta=3,check_sample=3;
 reg [3:0] applied=3,check_mode=3,last_check=3,check_recent=3,check_prev=3;
 // A USER2 command is held until the next host write. Reject skewed
 // intermediate codes when two or more bits cross the clock boundary.
 reg [3:0] mode_recent=3,mode_prev=3,mode_sync=3;
 always @(posedge aclk) begin
   mode_meta<=request;
   mode_sample<=mode_meta;
   mode_recent<=mode_sample;
   mode_prev<=mode_recent;
   if(mode_sample==mode_recent && mode_recent==mode_prev) mode_sync<=mode_prev;
 end
 always @(posedge pix) begin tx_meta<=applied;tx_sync<=tx_meta;end
 // Resynchronize applied across the async aclk -> ps_read_clk boundary with majority hold.
 always @(posedge read_clk) begin
   check_meta<=applied;
   check_sample<=check_meta;
   check_recent<=check_sample;
   check_prev<=check_recent;
   last_check<=check_mode;
   if(check_sample==check_recent && check_recent==check_prev) check_mode<=check_prev;
 end
 evip_modes::raster_t raster;
 assign raster=evip_modes::timing(tx_sync);
 wire [1:0] clock_id=evip_modes::clock_for(applied);
 wire check_sd=check_mode>=4 && check_mode<=7;
 wire check_fhd=check_mode==2 || check_mode==3;
 wire [11:0] expected_width=DENSE?640:HD50?1280:SD_DVI||check_sd?720:check_mode==0?640:check_fhd?1920:1280;
 wire [11:0] expected_height=STRESS?480:HD50?720:SD_DVI?(!check_mode[0]?576:480):
                            check_sd?(check_mode>=6?576:480):check_mode==0?480:check_fhd?1080:720;
 // In the SD fixture USER2 selects 480p, 576p, clock loss or HPD low.
 // The HDMI fixture retains the four production clock profiles.
 reg [19:0] restart=0;
 (* ASYNC_REG="TRUE" *) reg [1:0] blank_sync=0;
 wire apply_allowed=!(COLORS||STRESS) || blank_sync[1];
 always @(posedge aclk) begin
   if(REFERENCE && mode_sync!=applied && apply_allowed) restart<=20'd999999;
   else if(restart!=0) restart<=restart-1;
   tx_enable<=txlock && (REFERENCE ? restart==0 : !SD_DVI || applied[1]);
 end
 if(SD_DVI) begin:sd_source
   wire raw_fb,feedback,raw_fast,raw_pixel;
   MMCME2_BASE #(.CLKIN1_PERIOD(20.0),.CLKFBOUT_MULT_F(DENSE?17.625:13.5),
     .CLKOUT0_DIVIDE_F(DENSE?7.0:5.0),.CLKOUT1_DIVIDE(DENSE?35:25)) generator(
     .CLKIN1(ref50),.CLKFBIN(feedback),.CLKFBOUT(raw_fb),
     .CLKOUT0(raw_fast),.CLKOUT1(raw_pixel),.LOCKED(txlock),.RST(!ready),.PWRDWN(1'b0));
   BUFG fb_buf(.I(raw_fb),.O(feedback));
   BUFIO serial_buf(.I(raw_fast),.O(fast));
   BUFR #(.BUFR_DIVIDE("BYPASS"),.SIM_DEVICE("7SERIES")) pixel_io(
     .I(raw_pixel),.O(slow),.CE(1'b1),.CLR(1'b0));
   BUFG pixel_buf(.I(raw_pixel),.O(pix));
 end else begin:main_source
   evip_tx_clocks clocks(aclk,ready,ref50,HD50?2'd1:clock_id,pix,fast,slow,monitor,txlock);
 end
 wire pal=STRESS?1'b0:REFERENCE?!tx_sync[0]:tx_sync==2;
 reg [11:0] frame_id=0;
 reg [11:0] x=0,y=0;
 reg [3:0] previous_format=3;
 always @(posedge pix) previous_format<=tx_sync;
 evip_modes::raster_t previous_timing;
 assign previous_timing=evip_modes::timing(previous_format);
 always @(posedge pix) begin
   if(!run_tx) begin x<=0;y<=0;frame_id<=0;end
   // Resume inside vertical blanking even if the old line lies beyond the
   // last line of the new format. Aspect-only changes leave counters intact.
   else if(!SD_DVI && !REFERENCE && previous_format!=tx_sync &&
           (raster.ht!=previous_timing.ht || raster.vt!=previous_timing.vt)) begin
     x<=0;
     y<=raster.height;
   end
   else if(x==(DENSE?799:HD50?1979:SD_DVI?(pal?863:857):raster.ht-1'b1)) begin
     x<=0;
     if(y==(HD50?749:SD_DVI?(pal?624:524):raster.vt-1'b1)) begin y<=0;frame_id<=frame_id+1;end
     else y<=y+1;
   end
   else x<=x+1;
 end
 // SOF nibbles survive RGB limited-range round trip. Every other pixel
 // depends on both coordinates and a changing frame seed.
 wire [23:0] pattern=(x==0 && y==0) ?
   {frame_id[11:8],4'h8,frame_id[7:4],4'h8,frame_id[3:0],4'h8} :
   {x[7:0]^frame_id[7:0],y[7:0]^frame_id[11:4],
    x[7:0]^y[7:0]^frame_id[7:0]^{8{x[0]}}};
 wire audio_ready;
 wire [3:0] fclks;
 wire pcm_clk,read_clk,ps_read_raw,ps_read_fb,ps_read_locked;
 PS7 ps(.FCLKCLK(fclks),.FCLKCLKTRIGN(4'b0));
 BUFG pcm_buf(.I(fclks[0]),.O(pcm_clk));
 // Multiply PS FCLK0 (325/9 MHz = 36.111111 MHz) by 24/5 = 173.333333 MHz so RX read_clk
 // exceeds 1080p60 (148.5 MHz) while staying derived strictly from the independent PS crystal.
 PLLE2_BASE #(
   .CLKIN1_PERIOD(27.692),
   .CLKFBOUT_MULT(24),
   .DIVCLK_DIVIDE(1),
   .CLKOUT0_DIVIDE(5)
 ) ps_read_pll (
   .CLKIN1(pcm_clk),
   .CLKFBIN(ps_read_fb),
   .CLKFBOUT(ps_read_fb),
   .CLKOUT0(ps_read_raw),
   .LOCKED(ps_read_locked),
   .RST(1'b0),
   .PWRDWN(1'b0)
 );
 BUFG read_buf(.I(ps_read_raw),.O(read_clk));
 reg [31:0] acc=0;
 reg [23:0] sample_count=0;
 reg sample_valid=0;
 reg [31:0] frames=0,frames_gray=0,bad=0,samples=0,aerr=0;
 (* ASYNC_REG="TRUE" *) reg [31:0] frame_gray1=0,frame_gray2=0;
 reg [23:0] received=0;
 reg [23:0] sample_gray=0;
 (* ASYNC_REG="TRUE" *) reg [23:0] rx_gray1=0,rx_gray2=0;
 function automatic [23:0] gray_to_binary(input [23:0] value);
   begin
     gray_to_binary[23]=value[23];
     for(integer bit_index=22;bit_index>=0;bit_index--)
       gray_to_binary[bit_index]=gray_to_binary[bit_index+1]^value[bit_index];
   end
 endfunction
 reg [31:0] frame_base=0;
 reg sending=0,send_active=0;
 reg [2:0] empty_history=0;
 wire switching=applied!=mode_sync;
 // Change format only in the middle of vertical blanking. This keeps
 // old pixels out of the new mode's geometry and range checks.
 reg blank_window=0;
 always @(posedge pix)
   blank_window<=run_tx && y==((COLORS||STRESS)?(pal?12'd592:12'd496):raster.height+12'd16);
 // Synchronize PL readiness cleanly into PS read_clk for evip_rx_stream aresetn.
 reg pl_ready=0;
 (* ASYNC_REG="TRUE" *) reg [1:0] ps_ready_sync=0,ps_lock_read_sync=0;
 reg stream_ready=0;
 always @(posedge read_clk) begin
   ps_ready_sync<={ps_ready_sync[0],pl_ready};
   ps_lock_read_sync<={ps_lock_read_sync[0],ps_read_locked};
   stream_ready<=ps_ready_sync[1] && ps_lock_read_sync[1];
 end
 always @(posedge aclk) begin
   pl_ready<=ready;
   frame_gray1<=frames_gray;
   frame_gray2<=frame_gray1;
   empty_history<={empty_history[1:0],switching&&drained[1]};
   blank_sync<={blank_sync[0],blank_window};
   // Register send_active on aclk so pcm_clk go_reg sees a clean single-FF CDC source (no CDC-10).
   send_active<=sending && !switching;
   if(((SD_DVI || REFERENCE) && apply_allowed) ||
      (switching && (&empty_history) && blank_sync[1])) applied<=mode_sync;
   if(switching || !tx_enable) begin
     frame_base<=frame_gray2;
     sending<=0;
   end else if(frame_gray2!=frame_base) sending<=1;
 end
 (* ASYNC_REG="TRUE" *) reg [2:0] go=0;
 (* ASYNC_REG="TRUE" *) reg [1:0] drained=0;
 reg [23:0] gray=0;
 (* ASYNC_REG="TRUE" *) reg [23:0] gray1=0,gray2=0;
 reg [31:0] ticks=0,ticks_gray=0;
 (* ASYNC_REG="TRUE" *) reg [31:0] tgray1=0,tgray2=0;
 reg [31:0] sys_ticks=0;
 wire dc,ds,dd;
 reg [96:0] diag=0;
 BSCANE2 #(.JTAG_CHAIN(3)) user3(.TDO(diag[0]),.DRCK(dd),.CAPTURE(dc),.SHIFT(ds));
 reg req=0;
 (* ASYNC_REG="TRUE" *) reg [2:0] rq1=0;
 reg [31:0] sc=0;
 (* ASYNC_REG="TRUE" *) reg [87:0] st=0,st2=0;
 always @(posedge dd) begin
   st<={tgray2,gray2,sc};st2<=st;
   if(ds) diag<=diag>>1;
   if(dc) begin req<=!req;diag<={9'h16a,st2};end
 end
 always @(posedge aclk) begin
   sys_ticks<=sys_ticks+1;
   rx_gray1<=sample_gray;rx_gray2<=rx_gray1;
   received<=gray_to_binary(rx_gray2);
   rq1<={rq1[1:0],req};
   if(rq1[2]!=rq1[1]) sc<=sys_ticks;
   gray1<=gray;gray2<=gray1;
   tgray1<=ticks_gray;tgray2<=tgray1;
   drained<={drained[0],gray2==(received^(received>>1))};
 end
 always @(posedge pcm_clk) begin
   ticks<=ticks+1;
   ticks_gray<=ticks^(ticks>>1);
   gray<=sample_count^(sample_count>>1);
   go<={go[1:0],send_active};
   if(sample_valid&&audio_ready) begin sample_count<=sample_count+1;sample_valid<=0;end
   // Live PS7 FCLKCLK[0] runs at 325/9 MHz = 36.111111 MHz; accumulate in 9x ticks against 325 MHz.
   if(!go[2]) acc<=0;
   else if(acc>=325000000-(9*AUDIO_HZ)) begin acc<=acc+(9*AUDIO_HZ)-325000000;sample_valid<=1;end
   else acc<=acc+(9*AUDIO_HZ);
 end
`ifdef EVIP_REFERENCE
 evip_reference #(.HD50(HD50),.COLORS(COLORS),.DENSE(DENSE)) source(STRESS?tx_sync[1:0]:COLORS?tx_sync[3:2]:2'b0,frame_id[3:0],pix,fast,slow,tx_enable,pal,tx_sync[1],x,y,pattern,run_tx,txp,txn,op,on);
 assign audio_ready=0;
`else
 embedded_video_ip_7series_tx #(.DYNAMIC_COLOR_MODE(YCC_TEST),.AUDIO_SAMPLE_RATE_HZ(AUDIO_HZ),.ENABLE_HDMI_AUDIO(!SD_DVI),.USE_RUNTIME_VIDEO_PROFILE(1),
   .H_ACTIVE_SIZE(1280),.HBLANK_PIXELS(370),.H_SYNC_START(1390),.PIXEL_CLOCK_HZ(74250000)) tx(
   .pixel_clk(pix),.serial_clk(fast),.serdes_pixel_clk(slow),.audio_pcm_clk(pcm_clk),.aresetn(tx_enable),
   .pixel_resetn_out(run_tx),
   .hdmi_mode_request(!SD_DVI),.output_color_ycbcr(YCC_TEST != 0),.video_rgb(pattern),
   .video_de(SD_DVI?(x<720&&y<(pal?576:480)):previous_format==tx_sync && x<raster.width && y<raster.height),
   .hsync(SD_DVI?!(x>=(pal?732:736)&&x<(pal?796:798)):((x>=raster.hs && x<raster.he)==raster.positive)),
   .vsync(SD_DVI?!(y>=(pal?581:489)&&y<(pal?586:495)):((y>=raster.vs && y<raster.ve)==raster.positive)),.mode_timing_profile(tx_sync),
   .audio_pcm_tdata({~sample_count,sample_count}),.audio_pcm_tvalid(sample_valid),.audio_pcm_tready(audio_ready),
   .hdmi_audio_enable(1'b1),.audio_mute(1'b0),.audio_gain_q15(17'd32768),
   .tmds_tx_clk_p(txp),.tmds_tx_clk_n(txn),.tmds_tx_data_p(op),.tmds_tx_data_n(on));
`endif
 wire pclk,prst,lock,rd;
 wire [29:0] words;
 wire [2:0] align;
 wire [14:0] taps;
 wire [17:0] khz;
 wire pull_low;
`ifdef EVIP_DDC_PROBE
 evip_ddc_reader reader(.clk(aclk),.ready(ready),.hpd(tx_hpd),.scl(tx_scl),.sda(tx_sda));
`endif
 assign ddc_sda=pull_low?1'b0:1'bz;
 evip_rx_edid edid(.aclk(aclk),.aresetn(ready),.scl(ddc_scl),.sda(ddc_sda),.pull_low(pull_low),.hpd(rx_hpd),
   .wr_addr(8'd0),.wr_data(8'd0),.we(1'b0),.commit(1'b0),.disable_hpd(SD_DVI && !REFERENCE && applied==0),.rd_addr(8'd0));
 evip_rx_phy phy(aclk,ready,ref200,rxp,rxn,dp,dn,pclk,prst,words,align,taps,khz,lock,rd);
 wire [383:0] status;
 wire [23:0] vdata;
 wire [47:0] audio;
 wire valid,sof,eol,av;
 reg [15:0] lfsr=16'h1;
 always @(posedge read_clk) lfsr<={lfsr[14:0],lfsr[15]^lfsr[13]^lfsr[12]^lfsr[10]};
 wire vready=|lfsr[2:0],aready=|lfsr[6:4];
 evip_rx_stream stream(pclk,prst||!(&align),read_clk,stream_ready,words,vdata,valid,sof,eol,vready,
   audio,av,aready,status,,,read_clk);
 wire [11:0] incoming_id=COLORS?{8'b0,vdata[23:20]}:{vdata[23:20],vdata[15:12],vdata[7:4]};
 reg [11:0] received_id=0;
 reg seen_frame=0;
 reg sequence_error=0,geometry_error=0;
 reg [11:0] col=0,row=0;
 reg [23:0] next_sample=0;
 reg sample_error=0,check_audio=0;
 reg [47:0] captured_audio;
 reg [23:0] expected_sample;
`ifdef EVIP_STRESS
 reg [5:0] tone_phase=0;
 reg [23:0] tone_rom_q;
 reg [47:0] audio_q;
 reg tone_valid_q=0;
 reg [7:0] seeking=0;
 reg tone_lock=0,prev_zero=0;
 always @(posedge read_clk) begin
   if(check_mode!=last_check) begin seeking<=0;tone_lock<=0;prev_zero<=0;end
   else if(av&&aready) begin
     prev_zero<=audio[23:0]==0;
     if(tone_lock) tone_phase<=tone_phase==47?0:tone_phase+1;
     else if(prev_zero && audio[23:0]==evip_tone::sine(1)) begin tone_phase<=2;tone_lock<=1;end
     else if(!(&seeking)) seeking<=seeking+1;
   end
 end
`endif
 reg [11:0] next_id;
 wire [11:0] u=sof?0:col,v=sof?0:row;
 always @(posedge read_clk) begin
   if(check_mode!=last_check) seen_frame<=0;
   if(valid&&vready) begin
     if(sof) begin
       frames<=frames+1;
       frames_gray<=(frames+32'd1)^((frames+32'd1)>>1);
       received_id<=incoming_id;
       seen_frame<=1;
     end
     col<=eol?0:u+1;row<=eol?v+1:v;
   end
   next_id<=(received_id+12'd1)&(COLORS?12'h00f:12'hfff);
   sequence_error<=valid&&vready&&sof&&seen_frame&&incoming_id!=next_id;
   geometry_error<=valid&&vready&&
       (eol!=(u==(expected_width-1'b1)) ||
        (sof&&seen_frame&&(row!=(expected_height) || col!=0)));
   if(sequence_error||geometry_error) bad<=bad+1;
   if(sample_error) aerr<=aerr+1;
   captured_audio<=audio;
`ifdef EVIP_STRESS
   tone_rom_q<=evip_tone::sine(tone_phase);
   expected_sample<=tone_rom_q;
   audio_q<=audio;
   captured_audio<=audio_q;
   tone_valid_q<=av&&aready&&tone_lock;
   check_audio<=tone_valid_q;
   sample_error<=(&seeking) || (check_audio && (captured_audio[47:24]!=expected_sample ||
                                  captured_audio[23:0]!=expected_sample));
`else
   expected_sample<=next_sample;
   check_audio<=av&&aready;
   sample_error<=check_audio && (captured_audio[47:24]!=~captured_audio[23:0] ||
                                 captured_audio[23:0]!=expected_sample);
`endif
   if(av&&aready) begin
     samples<=samples+1;
     sample_gray<=(samples[23:0]+24'd1)^((samples[23:0]+24'd1)>>1);
     next_sample<=audio[23:0]+1;
   end
 end
 // Constant independent 8-bit quantization round-trip table.
 function automatic [7:0] reference(input [7:0] value);
   reg [2047:0] table_bits;
   begin
     table_bits=2048'hfffefdfbfbfaf9f8f7f6f4f4f3f2f1f0efededecebeae9e8e6e6e5e4e3e2e1e0e0dedddcdbdad9d9d7d6d5d4d3d2d0d0cfcecdcccbc9c9c8c7c6c5c4c2c2c1c0bfbebdbbbbbab9b8b7b6b4b4b3b2b1b0afadadacabaaa9a8a6a6a5a4a3a2a19f9f9e9d9c9b9a989897969594939292908f8e8d8c8b8b898887868584848281807f7e7d7b7b7a797877767474737271706f6d6d6c6b6a6968666665646362615f5f5e5d5c5b5a585857565554535151504f4e4d4c4b4b494847464544444241403f3e3d3d3b3a393837363634333231302f2f2d2c2b2a2928262625242322211f1f1e1d1c1b1a181817161514131111100f0e0d0c0a0a09080706050303020100;
     reference=table_bits[value*8+:8];
   end
 endfunction
 // Expected pixels are a constant BT.601 table, addressed by accepted
 // AXI beats only. No TX clock, coordinates or chroma samples cross over.
 function automatic [7:0] quant(input integer z);
   quant=z<0?0:z>=65280?255:z/256;
 endfunction
 function automatic [24*256-1:0] sd_table();
   integer i,l,d,e;
   for(i=0;i<256;i=i+1) begin
     l=298*(i<220?i:i<240?4+14*(i%16):i%2?144:64)+128;
     d=i<240?0:16*((i-240)/2)-56;
     e=i<240?0:7-d;
     sd_table[24*i+:24]={quant(l+409*e),quant(l+516*d),quant(l-100*d-208*e)};
   end
 endfunction
 localparam [6143:0] SD_TABLE=sd_table();
 reg [7:0] ramp=0,sd_index;
 // Constant slices avoid synthesizing an address multiplier at 200 MHz.
 wire [23:0] sd_rom[0:255];
 for(genvar address=0;address<256;address=address+1)
   assign sd_rom[address]=SD_TABLE[24*address+:24];
 wire [23:0] sd_expected=sd_rom[sd_index];
 reg sd_error=0;
 always @(posedge read_clk) begin
   if(valid&&vready) ramp<=eol?0:sof?1:ramp==219?0:ramp+1'b1;
   sd_index<=sof?{4'he,incoming_id[3:0]}:
       (check_mode[3:2]!=0 && received_id[0] && v!=0)?
       {4'hf,u[3:1]^v[2:0]^received_id[3:1],u[0]}:ramp;
 end
 reg [31:0] pixel_errors=0;
 reg [23:0] expected,actual,actual_pipe,index_pipe;
 reg valid_pipe;
 reg check;
 // Signed RBG deltas. Both limited-range matrices bound R/G by 2 and B by 3.
 reg signed [8:0] diff[0:2];
 reg check_diff=0,mismatch=0;
 always @(posedge read_clk) begin
   for(integer ch=0;ch<3;ch=ch+1)
     diff[ch]<=$signed({1'b0,actual[8*ch+:8]})-$signed({1'b0,expected[8*ch+:8]});
   check_diff<=check;
   mismatch<=check_diff && (diff[0]<-2 || diff[0]>2 || diff[1]<-3 || diff[1]>3 ||
                            diff[2]<-2 || diff[2]>2);
 end
 always @(posedge read_clk) begin
   index_pipe<=sof?{vdata[23:20],4'h8,vdata[15:12],4'h8,vdata[7:4],4'h8}:
     {received_id[7:0]^u[7:0],received_id[11:4]^v[7:0],
      received_id[7:0]^v[7:0]^u[7:0]^{8{u[0]}}};
   expected<=COLORS?sd_expected:DENSE||YCC_TEST || !REFERENCE&&(SD_DVI||check_mode==0)?index_pipe:{reference(index_pipe[23:16]),reference(index_pipe[15:8]),reference(index_pipe[7:0])};
   actual_pipe<=vdata;valid_pipe<=valid&&vready;
   actual<=actual_pipe;check<=valid_pipe;
   sd_error<=check && expected!=actual;
   if(!YCC_TEST && ((COLORS||STRESS)?sd_error:check && expected!=actual)) pixel_errors<=pixel_errors+1;
   if(YCC_TEST && mismatch) pixel_errors<=pixel_errors+1;
 end
 wire capture,shift,dr,sel,tdi;
 reg [639:0] scan;
 (* ASYNC_REG="TRUE" *) reg [2:0] lock_history=0;
 reg [7:0] rx_losses=0,tx_losses=0;
 reg [6:0] changes=0;
 reg [3:0] old_mode=3;
 reg old_tx=0;
 always @(posedge aclk) begin
   lock_history<={lock_history[1:0],lock};
   old_mode<=applied;old_tx<=tx_enable;
   if(old_mode!=applied) changes<=changes+1;
   if(old_tx&&!tx_enable) tx_losses<=tx_losses+1;
   if(lock_history[2:1]==2'b10) rx_losses<=rx_losses+1;
 end
 BSCANE2 #(.JTAG_CHAIN(1)) user1(.TDO(scan[0]),.DRCK(dr),.CAPTURE(capture),.SHIFT(shift),.SEL(sel),.TDI(tdi));
 // Each CAPTURE requests the next snapshot. Shift the previous frozen
 // snapshot only after a full scan has flushed the two DRCK stages.
 reg toggle=0;
 (* ASYNC_REG="TRUE" *) reg [2:0] cr=0,pr=0,rr=0;
 (* ASYNC_REG="TRUE" *) reg [1:0] hp=0,delay_ok=0;
 reg [403:0] psnap=0;
 reg [45:0] cs=0;
 reg [159:0] rs=0;
 always @(posedge pclk) begin
   pr<={pr[1:0],toggle};
   if(pr[2]!=pr[1]) psnap<={status,taps[13:0],align,prst,2'b00};
 end
 always @(posedge aclk) begin
   cr<={cr[1:0],toggle};
   hp<={hp[0],tx_hpd};delay_ok<={delay_ok[0],rd};
   if(cr[2]!=cr[1]) begin
     cs<={khz,!COLORS&&(SD_DVI||REFERENCE)?{applied[1:0],changes[5:0],tx_losses,rx_losses}:{applied,changes,tx_losses[5:0],rx_losses[6:0]},lock_history[2],delay_ok[1],tx_enable,hp[1]};
   end
 end
 always @(posedge read_clk) begin
   rr<={rr[1:0],toggle};
   if(rr[2]!=rr[1]) rs<={pixel_errors,aerr,samples,bad,frames};
 end
 (* ASYNC_REG="TRUE" *) reg [607:0] shadow,frozen;
 always @(posedge dr) begin
   shadow<={psnap[403:20],rs[159:128],psnap[19:6],cs[45:4],psnap[5:3],cs[3:2],psnap[2],cs[1:0],rs[127:0]};
   frozen<=shadow;
   if(capture) begin toggle<=!toggle;scan<={frozen,32'h210decaf};end
   else if(shift) scan<={tdi,scan[639:1]};
 end
endmodule
