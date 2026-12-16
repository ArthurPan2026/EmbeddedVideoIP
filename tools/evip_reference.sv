`timescale 1ns/1ps
// Test-only HDMI source. One AVI island per frame. Bypass the product
// scheduler and metadata generators so the sink can see additional VICs.
module evip_reference #(parameter HD50=0,COLORS=0,DENSE=0)(
 input wire [1:0] fmt,input wire [3:0] seed,
 input wire pix,fast,slow,enable,pal,wide,
 input wire [11:0] x,y, input wire [23:0] pattern,
 output wire run_tx,txp,txn,output wire [2:0] op,on);
 embedded_video_ip_reset_sync reset_pixel(.clk(pix),.async_aresetn(enable),.sync_aresetn(run_tx));
 wire [11:0] width=DENSE?640:HD50?1280:720,height=DENSE?480:HD50?720:pal?576:480;
 wire [11:0] total=DENSE?800:HD50?1980:pal?864:858,lines=DENSE?525:HD50?750:pal?625:525;
 wire hs=DENSE?!(x>=656&&x<752):HD50?(x>=1720&&x<1760):!(x>=(pal?732:736)&&x<(pal?796:798));
 wire vs=DENSE?!(y>=490&&y<492):HD50?(y>=725&&y<730):!(y>=(pal?581:489)&&y<(pal?586:495));
 wire [7:0] vic=DENSE?1:HD50?19:pal?(wide?18:17):(wide?3:2);
 wire [7:0] aspect=DENSE?8'h10:HD50||wide?8'h20:8'h10;
 wire [7:0] pb1={1'b0,fmt,5'b0};
 wire [7:0] pb2=aspect | (fmt==0?8'h00:8'h40);
 wire [7:0] checksum=8'h6f-pb1-pb2-vic;
 function automatic [63:0] protect(input [55:0] d,input integer n);
   reg [63:0] v;
   v=d;
   for(integer i=0;i<n;i=i+1) if(v[i]) v=v^(64'h107<<i);
   protect=v|d;
 endfunction
 localparam [63:0] HEADER=protect(56'h0d0282,24);
 wire [63:0] payload=protect({16'b0,vic,8'b0,pb2,pb1,checksum},56);
 // The island fits well inside a blank line, away from both sync edges.
 // CTS 8-15. H blank = 1+144+15, last blank = 1+251*144+15.
 // Each group has 12 controls, two guards, four packets and two guards.
 // The extra first control makes the first interval 13 characters.
 reg [7:0] phase=0;
 wire blank=x>=640 || y>=480;
 wire lead=x==640 && y<480;
 wire tail_blank=(y<479 || y==524) && x>=785;
 always @(posedge pix)
   if(!run_tx || !blank || lead || tail_blank || phase==143) phase<=0;
   else phase<=phase+1'b1;
 wire [4:0] index=DENSE?phase[4:0]-5'd14:x[4:0];
 wire send_avi=!DENSE || (y==479 && x>=655 && x<687);
 wire [9:0] t0,t1,t2,gb;
 hdmi_terc4_encoder a({DENSE?phase!=14:index!=0,send_avi&&HEADER[index],vs,hs},t0);
 hdmi_terc4_encoder b({3'd0,send_avi&&payload[{index,1'b0}]},t1);
 hdmi_terc4_encoder c({3'd0,send_avi&&payload[{index,1'b1}]},t2);
 hdmi_terc4_encoder g({2'b11,vs,hs},gb);
 wire [29:0] video;
 // Full RGB with explicit AVI Q=full would require a QS-capable sink.
 // Encode the default limited range for every CEA timing instead.
 function automatic [7:0] limit(input [7:0] v);
   limit=16+(219*v+127)/255;
 endfunction
 wire [23:0] rgb={limit(pattern[23:16]),limit(pattern[15:8]),limit(pattern[7:0])};
 // HDMI 1.4b Fig. 6-2. Encoder takes lanes 2,0,1 in that order.
 // Alternate a ramp and moving pairs. Reserve SOF for a frame number.
 wire colored=fmt!=0 && seed[0] && y!=0;
 wire [2:0] pair_no=x[3:1]^y[2:0]^seed[3:1];
 wire [7:0] cb=colored ? 8'd72+{pair_no,4'b0} : 128;
 wire [7:0] cr=colored ? 8'd191-{pair_no,4'b0} : 128;
 wire [7:0] luma=(x==0 && y==0) ? 20+14*seed :
                 colored ? (x[0]?160:80) : 16+(x%220);
 wire [23:0] stimulus=fmt==0 ? {3{luma}} :
                      fmt==1 ? {x[0]?cr:cb,8'b0,luma} : {cr,cb,luma};
 hdmi_tmds_video_encoder encoder(pix,fast,run_tx,DENSE?pattern:COLORS?stimulus:rgb,x<width&&y<height,hs,vs,
                                video[9:0],video[19:10],video[29:20]);
 reg [29:0] extra;
 reg [1:0] kind;
`ifdef EVIP_STRESS
 wire [1:0] sk;
 wire [29:0] se;
 evip_stimulus stim(pix,run_tx,fmt,x,y,hs,vs,sk,se);
`endif
 always @* begin
   kind=0;extra=0;
   if(DENSE && blank && !lead && !tail_blank) begin
     if(phase>=4 && phase<12) begin kind=1;extra={10'h0ab,10'h0ab,10'd0};end
     if(phase==12 || phase==13 || phase>=142) begin kind=2;extra={10'h133,10'h133,gb};end
     if(phase>=14 && phase<142) begin kind=2;extra={t2,t1,t0};end
   end
   if(!DENSE && y==height+1) begin
     if(x>=86&&x<94) begin kind=1;extra={10'h0ab,10'h0ab,10'd0};end
     if((x>=94&&x<96)||(x>=128&&x<130)) begin kind=2;extra={10'h133,10'h133,gb};end
     if(x>=96&&x<128) begin kind=2;extra={t2,t1,t0};end
   end
`ifdef EVIP_STRESS
   kind=sk;extra=se;
`endif
   if((y<height-1||y==lines-1)&&x>=total-10) begin
     kind=1;extra={10'h354,10'h0ab,10'd0};
     if(x>=total-2) begin kind=2;extra={10'h2cc,10'h133,10'h2cc};end
   end
 end
 reg [29:0] insert[0:2],drive;
 reg [1:0] select[0:2];
 always @(posedge pix) begin
   insert[0]<=extra;select[0]<=kind;
   for(integer k=1;k<3;k++) begin insert[k]<=insert[k-1];select[k]<=select[k-1];end
   case(select[2])
     1: drive<={insert[2][29:10],video[9:0]};
     2: drive<=insert[2];
     default:drive<=video;
   endcase
 end
 wire released;
 // One entry point for the asynchronous enable. Keep the serializer
 // held until the pixel pipeline is running, then release on slow.
 embedded_video_ip_reset_sync reset_serial(.clk(slow),.async_aresetn(run_tx),.sync_aresetn(released));
 hdmi_7series_output_serdes clk_lane(.pixel_clk(slow),.serial_clk(fast),.parallel_data(10'b1111100000),
     .areset(!released),.serial_p(txp),.serial_n(txn));
 for(genvar i=0;i<3;i++) begin:data_lane
   hdmi_7series_output_serdes lane(.pixel_clk(slow),.serial_clk(fast),.parallel_data(drive[10*i+:10]),
     .areset(!released),.serial_p(op[i]),.serial_n(on[i]));
 end
endmodule
