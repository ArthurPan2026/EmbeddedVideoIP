`timescale 1ns/1ps
// Recover channel bytes from TMDS without using the product RX.
module tb_evip_codes;
  bit clk=0, enable=0, hd=0;
  always #5 clk=!clk;
  logic [23:0] rgb;
  wire [23:0] converted;
  wire [9:0] c0,c1,c2;
  hdmi_rgb_to_ycbcr444_pipeline pipe(clk,enable,hd,rgb,converted);
  hdmi_tmds_video_encoder enc(clk,clk,enable,converted,1'b1,1'b0,1'b0,c0,c1,c2);
  logic [11:0] x,y;
  logic [1:0] fmt;
  wire active;
  evip_reference #(.COLORS(1)) refsrc(fmt,4'd1,clk,clk,clk,enable,1'b0,1'b0,
      x,y,24'd0,active,,,,);
  function automatic [7:0] unpack_byte(input [9:0] sym);
    logic [7:0] bits;
    bits=sym[7:0]^{8{sym[9]}};
    unpack_byte={(bits[7:1]^bits[6:0])^{7{!sym[8]}},bits[0]};
  endfunction
  task automatic check(input [7:0] value,input real target);
    integer diff;
    diff=value-$rtoi(target+0.5);
    if($isunknown(value)||diff>1||diff< -1)
      $fatal(1,"BT matrix %d target %f actual %d",hd,target,value);
  endtask
  integer i,j,k,r,g,b,yy,cb,cr,p;
  real kr,kb,l;
  logic [23:0] wanted,observed;
  initial begin
    x=0;y=0;fmt=0;rgb=0;
    repeat(4) @(negedge clk);
    enable=1;
    repeat(10) @(negedge clk);
    // Cartesian product of 16 levels per component, including endpoints.
    for(j=0;j<2;j++) begin
      hd=j;
      kr=hd?0.2126:0.299;
      kb=hd?0.0722:0.114;
      for(i=0;i<4096+13;i++) begin
        rgb={i[11:8],i[11:8],i[3:0],i[3:0],i[7:4],i[7:4]};
        @(negedge clk);
        if(i>=13) begin
          k=i-13;
          r=k[11:8]*17;g=k[7:4]*17;b=k[3:0]*17;
          l=kr*r+(1.0-kr-kb)*g+kb*b;
          check(unpack_byte(c1),16.0+219.0*l/255.0);
          check(unpack_byte(c0),128.0+112.0*(b-l)/(255.0*(1.0-kb)));
          check(unpack_byte(c2),128.0+112.0*(r-l)/(255.0*(1.0-kr)));
        end
      end
    end
    // Inspect the actual parallel symbols driving the three serializers.
    for(j=0;j<3;j++) for(k=0;k<9;k++) begin
      fmt=j;y=k;
      for(i=0;i<723;i++) begin
        x=i;
        @(negedge clk);
        if(i>=3) begin
          p=i-3;
          yy=k==0 && p==0 ? 34 : 16+p%220;
          cb=128;cr=128;
          if(k!=0 && j!=0) begin
            yy=p%2?160:80;
            cb=72+16*((p/2^k)%8);
            cr=263-cb;
          end
          case(j)
            0:wanted={3{yy[7:0]}};
            1:wanted={p[0]?cr[7:0]:cb[7:0],yy[7:0],8'h00};
            2:wanted={cr[7:0],yy[7:0],cb[7:0]};
          endcase
          observed={unpack_byte(refsrc.drive[29:20]),unpack_byte(refsrc.drive[19:10]),
                    unpack_byte(refsrc.drive[9:0])};
          if(observed!==wanted) $fatal(1,"lane bytes %d %d %d %h %h",j,k,p,observed,wanted);
        end
      end
    end
    $display("CODES_PASS matrix=8192 reference=19440");
    $finish;
  end
endmodule
