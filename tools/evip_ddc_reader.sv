`timescale 1ns/1ps
// Fixture-only open-drain E-DDC reader, clocked at 100 MHz.
// Read two blocks independently after each HPD assertion.
module evip_ddc_reader(
  input wire clk, ready, hpd,
  inout wire scl, sda
);
  reg drive_scl=0, drive_sda=0;
  assign scl=drive_scl ? 1'b0 : 1'bz;
  assign sda=drive_sda ? 1'b0 : 1'bz;
  (* ASYNC_REG="TRUE" *) reg [2:0] ck=7, da=7, plug=0;
  always @(posedge clk) begin
    ck<={ck[1:0],scl};
    da<={da[1:0],sda};
    plug<={plug[1:0],hpd};
  end

  localparam WAIT_HPD=0, START=1, SETUP=2, RISE=3, SAMPLE=4, FALL=5,
             RESTART=6, HIGH=7, STOP_LOW=8, STOP_HIGH=9, STOP_RELEASE=10,
             GAP=11, DONE=12;
  reg [3:0] state=WAIT_HPD;
  reg [8:0] divider=0;
  reg [7:0] index=0, incoming=0;
  reg [3:0] bit_no=0;
  reg [1:0] phase=0;
  reg [7:0] completed=0;
  reg failed=0;
  reg [11:0] min_period=4095, period=0;
  reg have_edge=0;
  always @(posedge clk) begin
    if (!ready || !plug[2]) begin
      period<=0; have_edge<=0; min_period<=4095;
    end else if (ck[2:1]==2'b01) begin
      if(have_edge && period<min_period) min_period<=period;
      period<=1; have_edge<=1;
    end else if (period!=4095) period<=period+1;
  end
  wire [7:0] outgoing=phase==0?8'ha0:phase==1?{index[7],7'd0}:8'ha1;
  wire [7:0] selected=outgoing << bit_no;
  wire last_byte=&index[6:0];
  (* ram_style="distributed" *) reg [7:0] captured[0:255];
  always @(posedge clk) begin
    if (!ready || !plug[2]) begin
      state<=WAIT_HPD; divider<=0; drive_scl<=0; drive_sda<=0;
      phase<=0; index<=0; bit_no<=0; failed<=0;
      if(!ready) completed<=0;
    end else if (divider!=299) divider<=divider+1;
    else begin
      divider<=0;
      case (state)
        WAIT_HPD: if (ck[2] && da[2]) begin drive_sda<=1; state<=START; end
        START: begin drive_scl<=1; state<=SETUP; end
        SETUP: begin
          drive_sda<=phase==3 ? bit_no==8 && !last_byte : bit_no<8 && !selected[7];
          state<=RISE;
        end
        RISE: begin drive_scl<=0; state<=SAMPLE; end
        SAMPLE: if(ck[2]) begin
          if(phase==3 && bit_no<8) incoming<={incoming[6:0],da[2]};
          if(phase!=3 && bit_no==8 && da[2]) failed<=1;
          state<=FALL;
        end
        FALL: begin
          drive_scl<=1;
          if(bit_no<8) begin bit_no<=bit_no+1; state<=SETUP; end
          else begin
            bit_no<=0;
            if(failed) state<=STOP_LOW;
            else if(phase==3) begin
              captured[index]<=incoming;
              index<=index+1;
              state<=last_byte ? STOP_LOW : SETUP;
            end else begin
              phase<=phase+1;
              state<=phase==1 ? RESTART : SETUP;
            end
          end
        end
        RESTART: begin drive_sda<=0; state<=HIGH; end
        HIGH: begin drive_scl<=0; state<=WAIT_HPD; end
        STOP_LOW: begin drive_sda<=1; state<=STOP_HIGH; end
        STOP_HIGH: begin drive_scl<=0; state<=STOP_RELEASE; end
        STOP_RELEASE: if(ck[2]) begin drive_sda<=0; state<=GAP; end
        GAP: begin
          if(failed || index==0) begin
            state<=DONE;
            if(!failed) completed<=completed+1;
          end else begin phase<=0; state<=WAIT_HPD; end
        end
        DONE: begin drive_sda<=0; drive_scl<=0; end
        default: begin failed<=1; state<=DONE; end
      endcase
    end
  end

  // USER3 reads the frozen RAM after STOP. Two identical complete reads
  // are required by the host. Header follows the 256 bytes, LSB first.
  wire dr,shift,capture;
  reg [11:0] address=0;
  wire [7:0] data=captured[address[10:3]];
  (* KEEP="TRUE" *) reg done_q=0;
  always @(posedge clk) done_q<=state==DONE;
  wire [31:0] flags={8'hdd,completed,2'b00,failed,done_q,min_period};
  (* ASYNC_REG="TRUE", SHREG_EXTRACT="NO" *) reg [31:0] meta, synced;
  wire tdo=address[11]?synced[address[4:0]]:data[address[2:0]];
  BSCANE2 #(.JTAG_CHAIN(3)) user3(.TDO(tdo),.DRCK(dr),.SHIFT(shift),.CAPTURE(capture));
  always @(posedge dr) begin
    meta<=flags; synced<=meta;
    if(capture) address<=0;
    else if(shift) address<=address+1;
  end
endmodule
