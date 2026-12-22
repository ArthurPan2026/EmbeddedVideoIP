// 8-20. Check full rasters on the write side of the production RX FIFO.
// XPM and the analogue front end are outside this simulation.
`timescale 1ps/1ps
module xpm_fifo_async #(parameter FIFO_WRITE_DEPTH=0, WRITE_DATA_WIDTH=0,READ_DATA_WIDTH=0,
 parameter string READ_MODE="",parameter FIFO_READ_LATENCY=0,parameter string FIFO_MEMORY_TYPE="",
 parameter CDC_SYNC_STAGES=0,parameter string USE_ADV_FEATURES="")(
 input wire rst,wr_clk,rd_clk,wr_en,rd_en,sleep,injectdbiterr,injectsbiterr,
 input wire [WRITE_DATA_WIDTH-1:0] din,output wire [READ_DATA_WIDTH-1:0] dout,
 output wire full,empty,wr_rst_busy,rd_rst_busy);
 assign full=0;assign empty=1;assign dout=0;assign wr_rst_busy=0;assign rd_rst_busy=0;
endmodule

module tb_evip_raster;
 bit clk=0,rst=1;
 int half_ps,w,h,hs,he,ht,vs,ve,vt,pol,vic;
 int x=0,y=0,i=0,j=0,complete=0;
 function automatic [23:0] pattern(input integer a,b);
   if(a==0 || b==0 || a==w-1 || b==h-1) return 24'hffffff;
   return {a[7:0],b[7:0],a[7:0]^b[7:0]};
 endfunction
 wire [29:0] enc;
 wire hsync=(x>=hs && x<he)==pol[0],vsync=(y>=vs && y<ve)==pol[0];
 hdmi_tmds_video_encoder tx(clk,clk,!rst,pattern(x,y),x<w&&y<h,hsync,vsync,
    enc[9:0],enc[19:10],enc[29:20]);
 // HDMI video preambles and guard bands, with no AVI to exercise
 // default RGB reconstruction independently of RX VIC lookup.
 bit [2:0] pre=0,gb=0;
 always @(posedge clk) begin
    pre<={pre[1:0],(y<h-1||y==vt-1)&&x>=ht-10};
    gb<={gb[1:0],(y<h-1||y==vt-1)&&x>=ht-2};
 end
 wire [29:0] bus=gb[2]?{10'h2cc,10'h133,10'h2cc}:pre[2]?{10'h354,10'h0ab,enc[9:0]}:enc;
 evip_rx_stream #(.AUDIO(0)) rx(.pixel_clk(clk),.link_reset(rst),.aclk(clk),.pcm_clk(clk),.aresetn(!rst),
    .words(bus),.video_ready(1'b1),.pcm_ready(1'b1));
 always @(posedge clk) if(!rst && rx.video_fifo.push) begin
    if(rx.video_fifo.din!=={i==0&&j==0,i==w-1,pattern(i,j)})
       $fatal(1,"VIC %d xy=%d,%d data=%h",vic,i,j,rx.video_fifo.din);
    if(i==w-1) begin
       i=0;
       if(j==h-1) begin j=0;complete++;end else j++;
    end else i++;
 end
 initial begin
   if(!$value$plusargs("half=%d",half_ps)||!$value$plusargs("vic=%d",vic)||
      !$value$plusargs("w=%d",w)||!$value$plusargs("h=%d",h)||
      !$value$plusargs("hs=%d",hs)||!$value$plusargs("he=%d",he)||!$value$plusargs("ht=%d",ht)||
      !$value$plusargs("vs=%d",vs)||!$value$plusargs("ve=%d",ve)||!$value$plusargs("vt=%d",vt)||
      !$value$plusargs("pol=%d",pol)) $fatal(1,"missing raster parameters");
   repeat(12) #(half_ps) clk=!clk;
   rst=0;
   repeat(3) for(y=0;y<vt;y++) for(x=0;x<ht;x++) begin
     #(half_ps) clk=1;
     #(half_ps) clk=0;
   end
   if(complete!=1 || i!=0 || j!=0 || rx.bad_frames || rx.errors || !rx.hdmi || !rx.stable ||
      rx.h_total!=ht || rx.v_total!=vt || rx.width!=w || rx.height!=h)
     $fatal(1,"VIC %d frames=%d geometry=%d,%d total=%d,%d",vic,complete,rx.width,rx.height,rx.h_total,rx.v_total);
   $display("RASTER_PASS VIC=%d half_ps=%d pixels=%d",vic,half_ps,w*h);
   $finish;
 end
endmodule
