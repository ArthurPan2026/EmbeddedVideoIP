// Arbitrary asynchronous edges, including coincident or stalled clocks.
// A single arbitrary data bit is sufficient for bitwise FIFO ordering.
// Coordinated reset, no midstream flush. Analog metastability is outside scope.
module evip_fifo_cdc_formal(
 input wire wr_clk,rd_clk,wr_valid,rd_ready,wr_data);
 reg rst_n=0;
 always @($global_clock) rst_n<=1;
 wire wr_ready,wr_full,rd_valid,rd_empty,rd_data;
 wire [2:0] wr_level,rd_level;
 audio_pcm_async_fifo #(.DATA_WIDTH(1),.ADDR_WIDTH(2)) dut(
   .wr_resetn(rst_n),.rd_resetn(rst_n),.wr_clear(1'b0),.rd_clear(1'b0),.*);
 reg [2:0] puts=0,gets=0;
 reg [3:0] history;
 always @(posedge wr_clk) if(rst_n && wr_ready && wr_valid) begin
   history[puts[1:0]]<=wr_data;
   puts<=puts+1'b1;
 end
 always @(posedge rd_clk) if(rst_n && rd_valid && rd_ready) gets<=gets+1'b1;
 wire [2:0] occupancy=puts-gets;
 always @($global_clock) if(rst_n) begin
   assert(occupancy<=4);
   if(wr_ready) assert(occupancy<4);
   if(rd_valid) begin
     assert(occupancy>0);
     assert(rd_data==history[gets[1:0]]);
   end
   cover(occupancy==4 && wr_full);
   cover(gets==5 && occupancy==0);
 end
endmodule
