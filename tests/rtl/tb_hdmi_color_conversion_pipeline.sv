`timescale 1ns/1ps
module tb_hdmi_color_conversion_pipeline;
  localparam integer PIPELINE_LATENCY = 10;

  logic pixel_clk = 1'b0;
  logic resetn = 1'b0;
  logic [7:0] video_vic = 8'd1;
  logic [23:0] rgb_input = 24'd0;
  logic [23:0] rgb_reference;
  logic [23:0] rgb_output;
  logic [23:0] y601_limited_reference, y601_full_reference;
  logic [23:0] y709_limited_reference, y709_full_reference;
  logic [23:0] y601_limited_output, y601_full_output;
  logic [23:0] y709_limited_output, y709_full_output;
  logic [23:0] rgb_expected_pipe [0:PIPELINE_LATENCY];
  logic [23:0] y601_limited_expected_pipe [0:PIPELINE_LATENCY];
  logic [23:0] y601_full_expected_pipe [0:PIPELINE_LATENCY];
  logic [23:0] y709_limited_expected_pipe [0:PIPELINE_LATENCY];
  logic [23:0] y709_full_expected_pipe [0:PIPELINE_LATENCY];
  integer queue_index;
  integer vector_index;
  integer pipeline_warmup_cycles = 0;

  always #5 pixel_clk = ~pixel_clk;

  hdmi_rgb_quantization u_rgb_reference (
    .video_vic(video_vic), .rgb_full_rbg(rgb_input), .rgb_default_rbg(rgb_reference)
  );
  hdmi_rgb_quantization_pipeline #(.LATENCY(PIPELINE_LATENCY)) u_rgb_pipeline (
    .pixel_clk(pixel_clk), .resetn(resetn), .video_vic(video_vic),
    .rgb_full_rbg(rgb_input), .rgb_default_rbg(rgb_output)
  );

  hdmi_rgb_to_ycbcr444 #(.COLORIMETRY(0), .YCC_RANGE(0)) u_y601_limited_reference (
    .rgb_rbg(rgb_input), .ycbcr_rbg(y601_limited_reference)
  );
  hdmi_rgb_to_ycbcr444_pipeline #(.COLORIMETRY(0), .YCC_RANGE(0), .LATENCY(PIPELINE_LATENCY)) u_y601_limited_pipeline (
    .pixel_clk(pixel_clk), .resetn(resetn), .use_709(1'b0), .rgb_rbg(rgb_input), .ycbcr_rbg(y601_limited_output)
  );

  hdmi_rgb_to_ycbcr444 #(.COLORIMETRY(0), .YCC_RANGE(1)) u_y601_full_reference (
    .rgb_rbg(rgb_input), .ycbcr_rbg(y601_full_reference)
  );
  hdmi_rgb_to_ycbcr444_pipeline #(.COLORIMETRY(0), .YCC_RANGE(1), .LATENCY(PIPELINE_LATENCY)) u_y601_full_pipeline (
    .pixel_clk(pixel_clk), .resetn(resetn), .use_709(1'b0), .rgb_rbg(rgb_input), .ycbcr_rbg(y601_full_output)
  );

  hdmi_rgb_to_ycbcr444 #(.COLORIMETRY(1), .YCC_RANGE(0)) u_y709_limited_reference (
    .rgb_rbg(rgb_input), .ycbcr_rbg(y709_limited_reference)
  );
  hdmi_rgb_to_ycbcr444_pipeline #(.COLORIMETRY(1), .YCC_RANGE(0), .LATENCY(PIPELINE_LATENCY)) u_y709_limited_pipeline (
    .pixel_clk(pixel_clk), .resetn(resetn), .use_709(1'b1), .rgb_rbg(rgb_input), .ycbcr_rbg(y709_limited_output)
  );

  hdmi_rgb_to_ycbcr444 #(.COLORIMETRY(1), .YCC_RANGE(1)) u_y709_full_reference (
    .rgb_rbg(rgb_input), .ycbcr_rbg(y709_full_reference)
  );
  hdmi_rgb_to_ycbcr444_pipeline #(.COLORIMETRY(1), .YCC_RANGE(1), .LATENCY(PIPELINE_LATENCY)) u_y709_full_pipeline (
    .pixel_clk(pixel_clk), .resetn(resetn), .use_709(1'b1), .rgb_rbg(rgb_input), .ycbcr_rbg(y709_full_output)
  );

  always @(posedge pixel_clk) begin
    if (!resetn) begin
      pipeline_warmup_cycles = 0;
      for (queue_index = 0; queue_index <= PIPELINE_LATENCY; queue_index = queue_index + 1) begin
        rgb_expected_pipe[queue_index] = 24'd0;
        y601_limited_expected_pipe[queue_index] = 24'd0;
        y601_full_expected_pipe[queue_index] = 24'd0;
        y709_limited_expected_pipe[queue_index] = 24'd0;
        y709_full_expected_pipe[queue_index] = 24'd0;
      end
    end else begin
      for (queue_index = PIPELINE_LATENCY; queue_index > 0; queue_index = queue_index - 1) begin
        rgb_expected_pipe[queue_index] = rgb_expected_pipe[queue_index-1];
        y601_limited_expected_pipe[queue_index] = y601_limited_expected_pipe[queue_index-1];
        y601_full_expected_pipe[queue_index] = y601_full_expected_pipe[queue_index-1];
        y709_limited_expected_pipe[queue_index] = y709_limited_expected_pipe[queue_index-1];
        y709_full_expected_pipe[queue_index] = y709_full_expected_pipe[queue_index-1];
      end
      rgb_expected_pipe[0] = rgb_reference;
      y601_limited_expected_pipe[0] = y601_limited_reference;
      y601_full_expected_pipe[0] = y601_full_reference;
      y709_limited_expected_pipe[0] = y709_limited_reference;
      y709_full_expected_pipe[0] = y709_full_reference;
      pipeline_warmup_cycles = pipeline_warmup_cycles + 1;
      #1;
      if (pipeline_warmup_cycles > PIPELINE_LATENCY) begin
        if (rgb_output !== rgb_expected_pipe[PIPELINE_LATENCY])
          $fatal(1, "RGB pipeline latency/value mismatch: got %06h expected %06h", rgb_output, rgb_expected_pipe[PIPELINE_LATENCY]);
        if (y601_limited_output !== y601_limited_expected_pipe[PIPELINE_LATENCY])
          $fatal(1, "BT.601 limited YCbCr pipeline mismatch: got %06h expected %06h", y601_limited_output, y601_limited_expected_pipe[PIPELINE_LATENCY]);
        if (y601_full_output !== y601_full_expected_pipe[PIPELINE_LATENCY])
          $fatal(1, "BT.601 full YCbCr pipeline mismatch: got %06h expected %06h", y601_full_output, y601_full_expected_pipe[PIPELINE_LATENCY]);
        if (y709_limited_output !== y709_limited_expected_pipe[PIPELINE_LATENCY])
          $fatal(1, "BT.709 limited YCbCr pipeline mismatch: got %06h expected %06h", y709_limited_output, y709_limited_expected_pipe[PIPELINE_LATENCY]);
        if (y709_full_output !== y709_full_expected_pipe[PIPELINE_LATENCY])
          $fatal(1, "BT.709 full YCbCr pipeline mismatch: got %06h expected %06h", y709_full_output, y709_full_expected_pipe[PIPELINE_LATENCY]);
      end
    end
  end

  initial begin
    repeat (3) @(negedge pixel_clk);
    resetn = 1'b1;
    for (vector_index = 0; vector_index < 1024; vector_index = vector_index + 1) begin
      @(negedge pixel_clk);
      rgb_input = {
        8'(vector_index & 255),
        8'((vector_index * 37 + 11) & 255),
        8'((vector_index * 73 + 29) & 255)
      };
      case ((vector_index / 256) & 3)
        0: video_vic = 8'd1;
        1: video_vic = 8'd4;
        2: video_vic = 8'd16;
        default: video_vic = 8'd34;
      endcase
    end
    repeat (PIPELINE_LATENCY + 2) @(negedge pixel_clk);
    $display("TEST_PASS: ten-cycle RGB and BT.601/BT.709 YCbCr pipelines match combinational references");
    $finish;
  end
endmodule
