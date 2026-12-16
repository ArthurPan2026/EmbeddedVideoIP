`timescale 1ns/1ps
module tb_evip_edid_rom #(parameter bit STANDALONE=1);
  for (genvar i=0;i<4;i++) begin : variants
    evip_rx_edid #(.AUDIO(i<2), .YCC(i%2==0)) dut();
    initial $display("EDID_ROM %d %0512h", i, dut.ROM);
  end
  if (STANDALONE) initial #1 $finish;
endmodule
