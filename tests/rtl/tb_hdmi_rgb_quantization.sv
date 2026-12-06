`timescale 1ns/1ps
module tb_hdmi_rgb_quantization;
  logic [7:0] vic;
  logic [23:0] full_pixel;
  logic [23:0] default_pixel;
  logic [7:0] previous_component;
  integer sample;
  integer mode_index;

  function automatic logic [7:0] reference_full_to_limited(input logic [7:0] component);
    logic [17:0] product;
    begin
      product = (18'(component) * 18'd219) + 18'd127;
      reference_full_to_limited = 8'd16 + (product / 18'd255);
    end
  endfunction

  hdmi_rgb_quantization dut (
    .video_vic(vic),
    .rgb_full_rbg(full_pixel),
    .rgb_default_rbg(default_pixel)
  );

  initial begin
    vic = 8'd1;
    full_pixel = 24'h0012F0;
    #1;
    if (default_pixel !== full_pixel)
      $fatal(1, "VIC1 must preserve full-range RGB: %06h", default_pixel);

    for (mode_index = 0; mode_index < 3; mode_index = mode_index + 1) begin
      case (mode_index)
        0: vic = 8'd4;
        1: vic = 8'd34;
        default: vic = 8'd16;
      endcase
      previous_component = 8'd0;
      for (sample = 0; sample < 256; sample = sample + 1) begin
        full_pixel = {8'(sample), 8'(255-sample), 8'((sample*73+19) & 255)};
        #1;
        if (default_pixel !== {
              reference_full_to_limited(full_pixel[23:16]),
              reference_full_to_limited(full_pixel[15:8]),
              reference_full_to_limited(full_pixel[7:0])
            })
          $fatal(1, "VIC%0d exact quantization mismatch at input %06h: %06h", vic, full_pixel, default_pixel);
        if ((default_pixel[23:16] < 8'd16) ||
            (default_pixel[23:16] > 8'd235) ||
            (default_pixel[15:8] < 8'd16) ||
            (default_pixel[15:8] > 8'd235) ||
            (default_pixel[7:0] < 8'd16) ||
            (default_pixel[7:0] > 8'd235))
          $fatal(1, "VIC%0d output outside limited RGB range: %06h", vic, default_pixel);
        if ((sample != 0) && (default_pixel[23:16] < previous_component))
          $fatal(1, "VIC%0d quantization is not monotonic at %0d", vic, sample);
        previous_component = default_pixel[23:16];
      end
      full_pixel = 24'h000000;
      #1;
      if (default_pixel !== 24'h101010)
        $fatal(1, "VIC%0d black must map to 16: %06h", vic, default_pixel);
      full_pixel = 24'hFFFFFF;
      #1;
      if (default_pixel !== 24'hEBEBEB)
        $fatal(1, "VIC%0d white must map to 235: %06h", vic, default_pixel);
      full_pixel = 24'h808080;
      #1;
      if (default_pixel !== 24'h7E7E7E)
        $fatal(1, "VIC%0d mid-gray mapping mismatch: %06h", vic, default_pixel);
      full_pixel = 24'h00FF80;
      #1;
      if (default_pixel !== 24'h10EB7E)
        $fatal(1, "VIC%0d component mapping mismatch: %06h", vic, default_pixel);
    end

    $display("TEST_PASS: per-VIC RGB default quantization");
    $finish;
  end
endmodule
