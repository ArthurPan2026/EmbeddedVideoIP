`timescale 1ns/1ps
// Apply the HDMI default RGB quantization range for the active video format.
// VGA is full range; the supported CEA VICs use limited range.
module hdmi_rgb_quantization (
  input  logic [7:0]  video_vic,
  input  logic [23:0] rgb_full_rbg,
  output logic [23:0] rgb_default_rbg
);
  function automatic logic [7:0] full_to_limited(input logic [7:0] component);
    logic [17:0] product;
    logic [17:0] quotient;
    begin
      // Map nominal full-range 0..255 to the HDMI/CEA limited range 16..235.
      product = (18'(component) * 18'd219) + 18'd127;
      quotient = product / 18'd255;
      full_to_limited = 8'd16 + quotient[7:0];
    end
  endfunction

  always_comb begin
    if (video_vic == 8'd1) begin
      rgb_default_rbg = rgb_full_rbg;
    end else begin
      rgb_default_rbg = {
        full_to_limited(rgb_full_rbg[23:16]),
        full_to_limited(rgb_full_rbg[15:8]),
        full_to_limited(rgb_full_rbg[7:0])
      };
    end
  end
endmodule
