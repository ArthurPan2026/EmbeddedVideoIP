`timescale 1ns/1ps
module tb_hdmi_phase_credit_math;
  logic [31:0] pixel_clock_hz = 32'd0;
  logic [31:0] h_total = 32'd2200;
  logic [7:0] video_vic = 8'd1;
  logic signed [63:0] forced_phase_error = 64'sd0;
  logic [2:0] forced_buffered_count = 3'd0;
  logic [2:0] expected_count;
  logic signed [34:0] actual_delta;
  logic [34:0] actual_delta_magnitude, expected_phase_delta_magnitude;
  logic [35:0] actual_threshold;
  logic [3:0] total_clocks;
  logic [2:0] expected_committed_count;
  logic expected_ge2, expected_ge3, expected_ge4;
  logic signed [63:0] phase_error_after_update;
  integer profile_index, count_index, threshold_index, commit_index, buffer_index, error_index;
  logic [7:0] vic_value;
  logic [31:0] pclk_value;

  hdmi_pcm_packet_source #(
    .ENABLE_HDMI_AUDIO(1'b1),
    .AUDIO_SAMPLE_RATE_HZ(192_000),
    .USE_PACKET_PHASE_CREDIT(1'b1),
    .USE_VIDEO_PROFILE_CLOCKS(1'b1),
    .VGA_PROFILE_CLOCK_HZ(25_178_571),
    .HD_PROFILE_CLOCK_HZ(74_250_000)
  ) dut (
    .pixel_clk(1'b0), .audio_pcm_clk(1'b0),
    .pixel_clock_hz(pixel_clock_hz), .h_total(h_total), .video_vic(video_vic),
    .pixel_aresetn(1'b0), .audio_pcm_aresetn(1'b0), .hdmi_mode_active(1'b1),
    .vsync(1'b0), .line_prepare(1'b0), .second_slot_window(1'b0),
    .packet_active(1'b0), .packet_island_committed(1'b0),
    .audio_pcm_tdata(48'd0), .audio_pcm_tvalid(1'b0), .audio_pcm_tready(),
    .hdmi_audio_enable(1'b1), .audio_mute(1'b0), .audio_gain_q15(17'd32768),
    .packet_ready(1'b0), .packet_valid(), .packet_cancel(), .packet_cancel_link(),
    .packet_header(), .packet_sub0(), .packet_sub1(), .packet_sub2(), .packet_sub3(),
    .audio_underflow_event(), .audio_overflow_event()
  );

  function automatic logic [2:0] reference_count(
    input logic signed [63:0] phase_error,
    input logic [31:0] pclk,
    input logic [2:0] buffered
  );
    begin
      if (buffered == 3'd0)
        reference_count = 3'd0;
      else if ((pclk == 32'd0) || (phase_error <= 64'sd0))
        reference_count = (buffered < 3'd1) ? buffered : 3'd1;
      else if (phase_error >= (64'sd4 * $signed({32'd0,pclk})))
        reference_count = (buffered < 3'd4) ? buffered : 3'd4;
      else if (phase_error >= (64'sd3 * $signed({32'd0,pclk})))
        reference_count = (buffered < 3'd3) ? buffered : 3'd3;
      else if (phase_error >= (64'sd2 * $signed({32'd0,pclk})))
        reference_count = (buffered < 3'd2) ? buffered : 3'd2;
      else
        reference_count = 3'd1;
    end
  endfunction

  initial begin
    for (profile_index = 0; profile_index < 4; profile_index = profile_index + 1) begin
      case (profile_index)
        0: begin vic_value = 8'd1; pclk_value = 32'd25_178_571; end
        1: begin vic_value = 8'd4; pclk_value = 32'd74_250_000; end
        2: begin vic_value = 8'd16; pclk_value = 32'd148_500_000; end
        default: begin vic_value = 8'd34; pclk_value = 32'd74_250_000; end
      endcase
      video_vic = vic_value;
      pixel_clock_hz = 32'd12345; // Runtime input must not override the VIC profile table.
      #1;

      for (count_index = 1; count_index <= 4; count_index = count_index + 1) begin
        actual_delta = dut.sample_phase_delta_for_packet(video_vic, 3'(count_index), pixel_clock_hz);
        actual_delta_magnitude = dut.sample_phase_delta_magnitude_for_packet(
            video_vic, 3'(count_index), pixel_clock_hz);
        if ($signed(actual_delta) !== (192_000 - (count_index * pclk_value)))
          $fatal(1, "VIC%0d sample-count %0d phase delta mismatch: got %0d", video_vic, count_index, $signed(actual_delta));
        if (actual_delta_magnitude !== 35'((count_index * pclk_value >= 192_000) ?
                                           count_index * pclk_value - 192_000 :
                                           192_000 - count_index * pclk_value))
          $fatal(1, "VIC%0d sample-count %0d phase delta magnitude mismatch: got %0d", video_vic, count_index, actual_delta_magnitude);
      end
      for (threshold_index = 2; threshold_index <= 4; threshold_index = threshold_index + 1) begin
        for (commit_index = 0; commit_index <= 4; commit_index = commit_index + 1) begin
          total_clocks = 4'(threshold_index + commit_index);
          actual_threshold = dut.phase_credit_next_threshold(video_vic, total_clocks, pixel_clock_hz);
          if (actual_threshold !== 36'((threshold_index + commit_index) * pclk_value - 192_000))
            $fatal(1, "VIC%0d threshold %0d commit %0d mismatch: got %0d", video_vic, threshold_index, commit_index, actual_threshold);
        end
      end

      for (buffer_index = 0; buffer_index <= 4; buffer_index = buffer_index + 1) begin
        force dut.g_hdmi_audio_enabled.buffered_sample_count = 3'(buffer_index);
        for (error_index = 0; error_index < 13; error_index = error_index + 1) begin
          case (error_index)
            0: forced_phase_error = -64'sd1;
            1: forced_phase_error = 64'sd0;
            2: forced_phase_error = 64'sd1;
            3: forced_phase_error = 64'(2*pclk_value-1);
            4: forced_phase_error = 64'(2*pclk_value);
            5: forced_phase_error = 64'(3*pclk_value-1);
            6: forced_phase_error = 64'(3*pclk_value);
            7: forced_phase_error = 64'(4*pclk_value-1);
            8: forced_phase_error = 64'(4*pclk_value);
            9: forced_phase_error = 64'sd17179869183;
            10: forced_phase_error = 64'sd17179869184;
            11: forced_phase_error = 64'sh7fff_ffff_ffff_ffff;
            default: forced_phase_error = 64'sh8000_0000_0000_0000;
          endcase
          force dut.g_hdmi_audio_enabled.packet_sample_phase_error = forced_phase_error;
          force dut.g_hdmi_audio_enabled.phase_ge_2x_q =
              (forced_phase_error >= (64'sd2 * $signed({32'd0,pclk_value})));
          force dut.g_hdmi_audio_enabled.phase_ge_3x_q =
              (forced_phase_error >= (64'sd3 * $signed({32'd0,pclk_value})));
          force dut.g_hdmi_audio_enabled.phase_ge_4x_q =
              (forced_phase_error >= (64'sd4 * $signed({32'd0,pclk_value})));
          #1;
          expected_count = reference_count(forced_phase_error, pclk_value, 3'(buffer_index));
          if (dut.g_hdmi_audio_enabled.packet_sample_count_to_send !== expected_count)
            $fatal(1, "VIC%0d phase error %0d buffered %0d: got %0d expected %0d", video_vic,
                   forced_phase_error, buffer_index,
                   dut.g_hdmi_audio_enabled.packet_sample_count_to_send, expected_count);

          for (commit_index = 0; commit_index <= 4; commit_index = commit_index + 1) begin
            force dut.g_hdmi_audio_enabled.sample_packet_buffer_commit = (commit_index != 0);
            force dut.g_hdmi_audio_enabled.packet_sample_count_q = 3'(commit_index);
            force dut.g_hdmi_audio_enabled.packet_sample_phase_delta_q =
                35'(192_000 - (commit_index * pclk_value));
            expected_phase_delta_magnitude = 35'((commit_index * pclk_value >= 192_000) ?
                                                  commit_index * pclk_value - 192_000 :
                                                  192_000 - commit_index * pclk_value);
            force dut.g_hdmi_audio_enabled.packet_sample_phase_delta_magnitude_q =
                expected_phase_delta_magnitude;
            phase_error_after_update = forced_phase_error + 64'sd192000 -
                                       64'(commit_index * pclk_value);
            #1;
            expected_ge2 = (phase_error_after_update >= (64'sd2 * $signed({32'd0,pclk_value})));
            expected_ge3 = (phase_error_after_update >= (64'sd3 * $signed({32'd0,pclk_value})));
            expected_ge4 = (phase_error_after_update >= (64'sd4 * $signed({32'd0,pclk_value})));
            if (dut.g_hdmi_audio_enabled.phase_ge_2x_next !== expected_ge2 ||
                dut.g_hdmi_audio_enabled.phase_ge_3x_next !== expected_ge3 ||
                dut.g_hdmi_audio_enabled.phase_ge_4x_next !== expected_ge4)
              $fatal(1, "VIC%0d next-phase flags mismatch at error %0d commit %0d", video_vic, forced_phase_error, commit_index);
          end
          release dut.g_hdmi_audio_enabled.sample_packet_buffer_commit;
          release dut.g_hdmi_audio_enabled.packet_sample_count_q;
          release dut.g_hdmi_audio_enabled.packet_sample_phase_delta_q;
          release dut.g_hdmi_audio_enabled.packet_sample_phase_delta_magnitude_q;
        end
      end
      release dut.g_hdmi_audio_enabled.buffered_sample_count;
      release dut.g_hdmi_audio_enabled.packet_sample_phase_error;
      release dut.g_hdmi_audio_enabled.phase_ge_2x_q;
      release dut.g_hdmi_audio_enabled.phase_ge_3x_q;
      release dut.g_hdmi_audio_enabled.phase_ge_4x_q;
    end
    $display("TEST_PASS: phase-credit tables, staged flags and sample-count selection match exact 64-bit reference at every VIC boundary");
    $finish;
  end
endmodule
