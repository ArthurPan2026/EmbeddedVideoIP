// One formal step per pixel edge. Stalls and stream restarts are arbitrary.
module hdmi_fractional_cts_formal(input wire clk, clear, advance);
  reg rst_n = 0;
  always @(posedge clk) rst_n <= 1;
  for (genvar j=0; j<2; j++) begin : family
    localparam integer NUM = j ? 1650000 : 1485000;
    wire [19:0] cts;
    hdmi_fractional_cts #(.NUM(NUM),.DEN(59)) dut(.*);
    // Credit = ideal cumulative numerator minus 59 * actual cumulative CTS.
    // Bounding it to [0,58] proves a sub-period cumulative error at every prefix.
    reg signed [31:0] debt;
    wire signed [31:0] next_debt = debt + NUM - 59 * $signed({1'b0,cts});
    always @(posedge clk) begin
      if (!rst_n || clear) debt <= 0;
      else if (advance) debt <= next_debt;
      if (rst_n) begin
        assert(debt >= 0 && debt < 59);
        assert(cts == NUM/59 || cts == NUM/59+1);
        if ($past(rst_n && !clear && !advance)) assert($stable(cts));
        cover(advance && !clear && cts == NUM/59+1);
      end
    end
  end
endmodule
