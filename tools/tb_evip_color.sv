`timescale 1ns/1ps
// Pixel arithmetic test. The AVI parser is exercised in tb_evip_rx.
module tb_evip_color;
  reg p=0, a=0, rst=1, stall=0, check_pixels=0;
  always #5 p=!p;
  always #3 a=!a;
  reg [29:0] words={3{10'h354}};
  wire [23:0] data;
  wire valid, sof, last;
  wire [383:0] status;
  reg [15:0] lfsr=1;
  wire ready=!stall && |lfsr[2:0];
  evip_rx_stream #(.AUDIO(0)) dut(p,rst,a,!rst,words,data,valid,sof,last,ready,,,1'b1,status,,,a);
  integer count=0, mode=0;
  reg [25:0] held;
  reg blocked=0;
  function automatic integer clip(input real v);
    clip=v<0?0:(v>255?255:$rtoi(v+0.5));
  endfunction
  function automatic integer delta(input integer x,y);
    delta=x>y?x-y:y-x;
  endfunction
  function automatic [9:0] symbol(input [7:0] x);
    reg [7:0] q;
    q[0]=x[0];
    for(integer i=1;i<8;i++) q[i]=q[i-1]^x[i];
    symbol={2'b01,q};
  endfunction
  task automatic line;
    for(integer i=0;i<320;i++) begin
      @(negedge p);
      words={symbol(mode==1 && !i[0]?90:240),symbol(16+i%180),symbol(mode==1?0:90)};
    end
    repeat(12) @(negedge p) words={3{10'h354}};
  endtask
  task automatic frame;
    repeat(240) line();
    repeat(16) @(negedge p) words={10'h354,10'h354,10'h154};
    repeat(16) @(negedge p) words={3{10'h354}};
  endtask
  always @(posedge a) begin
    lfsr<={lfsr[14:0],lfsr[15]^lfsr[13]^lfsr[12]^lfsr[10]};
    if(!rst && blocked && (!valid || held!=={sof,last,data})) $fatal(1,"unstable stream");
    held<={sof,last,data};
    blocked<=!rst&&valid&&!ready;
    if(check_pixels && valid && ready) begin
      if(sof!==(count==0) || last!==(count%320==319)) $fatal(1,"SOF/EOL %d",count);
      if($isunknown(data) ||
         delta(data[23:16],clip(1.16438*(count%320%180)+1.79274*112))>1 ||
         delta(data[15:8],clip(1.16438*(count%320%180)-2.1124*38))>1 ||
         delta(data[7:0],clip(1.16438*(count%320%180)+0.21325*38-0.53291*112))>1)
        $fatal(1,"color mode %d pixel %d value %h",mode,count,data);
      count<=count+1;
    end
  end
  initial begin
    for(mode=1;mode<=2;mode++) begin
      rst=1;repeat(50) @(negedge p);rst=0;
      if(mode==1) force dut.avi=32'h10008020;
      else force dut.avi=32'h10008040;
      repeat(50) @(negedge p);
      count=0;check_pixels=1;
      repeat(3) frame();
      repeat(80) @(negedge p);
      if(count!=76800) $fatal(1,"missing frame %0d",count);
      check_pixels=0;stall=1;frame();
      if(status[111:96]!==16'd1) $fatal(1,"overflow %h",status[127:96]);
      stall=0;repeat(5000) @(negedge a);
      count=0;check_pixels=1;frame();repeat(80) @(negedge p);
      if(count!=76800) $fatal(1,"recovery frame %d",count);
      check_pixels=0;
      release dut.avi;
    end
    $display("COLOR_PASS BT709 limited 422 444 randomized stalls drop and SOF recovery");
    $finish;
  end
endmodule
