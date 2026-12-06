`timescale 1ns/1ps
module tb_hdmi_cts730_tone_480p60;
  localparam integer PIXEL_CLOCK_HZ = 25_178_571;
  localparam integer AUDIO_RATE_HZ = 48_000;
  localparam integer H_TOTAL = 800;
  localparam integer H_ACTIVE = 640;
  localparam integer H_SYNC_START = 656;
  localparam integer H_SYNC_WIDTH = 96;
  localparam integer V_TOTAL = 525;
  localparam integer V_ACTIVE = 480;
  localparam integer V_SYNC_START = 490;
  localparam integer MAX_SAMPLES = 40_000;
  localparam logic [2:0] MODE_DATA_PAYLOAD = 3'd6;

  logic pixel_clk = 1'b0;
  logic resetn = 1'b0;
  logic hdmi_audio_enable = 1'b0;
  logic pcm_gen_enable = 1'b0;
  logic [31:0] raster_x = 0;
  logic [31:0] raster_y = 0;
  integer sample_phase = 0;
  integer source_sequence = 0;
  logic signed [23:0] tone_value = '0;
  logic [47:0] pcm = '0;
  logic pcm_valid = 1'b0;

  logic [10:0] de_pipe = '0;
  logic [10:0] hs_pipe = 11'h7ff;
  logic [10:0] vs_pipe = 11'h7ff;
  wire video_de_lookahead = (raster_x < H_ACTIVE) && (raster_y < V_ACTIVE);
  wire hsync_pulse = (raster_x >= H_SYNC_START) &&
                     (raster_x < H_SYNC_START + H_SYNC_WIDTH);
  wire vsync_pulse = (raster_y >= V_SYNC_START) &&
                     (raster_y < V_SYNC_START + 2);
  wire hsync_raw = !hsync_pulse;
  wire vsync_raw = !vsync_pulse;

  wire hdmi_mode_active;
  wire line_prepare, second_slot_window, packet_island_committed, packet_start;
  wire [2:0] symbol_mode;
  wire packet_valid, packet_ready, packet_cancel, packet_cancel_link;
  wire packet_cancel_sched, packet_cancel_assembler, packet_cancel_link_assembler;
  wire packet_loaded, packet_loaded_avi, packet_active, packet_done;
  wire [23:0] packet_header;
  wire [55:0] packet_sub0, packet_sub1, packet_sub2, packet_sub3;
  wire [8:0] packet_data;
  wire audio_pcm_tready, audio_underflow_event, audio_overflow_event;

  integer expected_left [0:MAX_SAMPLES-1];
  integer expected_right [0:MAX_SAMPLES-1];
  integer accepted_count = 0;
  integer transmitted_count = 0;
  integer tone_samples_written = 0;
  integer tone_zero_crossings = 0;
  integer line_prepare_count = 0;
  integer sample_packet_count = 0;
  integer acr_packet_count = 0;
  integer underflow_count = 0;
  integer sequence_errors = 0;
  integer drain_timeout = 0;
  integer sample_slot;
  integer sample_value;
  integer sample_right;
  integer file_seek_result;
  logic tone_previous_negative = 1'b0;
  logic tone_previous_valid = 1'b0;
  logic measurement_active = 1'b0;
  real measure_start_ns = 0.0;
  real measure_end_ns = 0.0;
  real measure_duration_ns = 0.0;
  real actual_fs_hz = 0.0;
  real actual_tone_hz = 0.0;
  integer tone_file;
  integer tone_data_bytes;

  always begin
    #(500_000_000.0 / PIXEL_CLOCK_HZ);
    pixel_clk = ~pixel_clk;
  end

  function automatic logic signed [23:0] sine_1khz(input integer frame_index);
    real angle;
    integer quantized;
    begin
      angle = 6.28318530717958647692 * (frame_index % 48) / 48.0;
      quantized = $rtoi(8_000_000.0 * $sin(angle)) + (frame_index % 5) - 2;
      sine_1khz = 24'(quantized);
    end
  endfunction

  task automatic write_u16(input logic [15:0] value);
    begin
      $fwrite(tone_file, "%c%c", value[7:0], value[15:8]);
    end
  endtask

  task automatic write_u32(input logic [31:0] value);
    begin
      $fwrite(tone_file, "%c%c%c%c", value[7:0], value[15:8], value[23:16], value[31:24]);
    end
  endtask

  task automatic write_wave_header(input logic [31:0] data_bytes);
    begin
      $fwrite(tone_file, "RIFF");
      write_u32(32'd36 + data_bytes);
      $fwrite(tone_file, "WAVEfmt ");
      write_u32(32'd16);
      write_u16(16'd1);
      write_u16(16'd2);
      write_u32(32'(AUDIO_RATE_HZ));
      write_u32(32'(AUDIO_RATE_HZ * 4));
      write_u16(16'd4);
      write_u16(16'd16);
      $fwrite(tone_file, "data");
      write_u32(data_bytes);
    end
  endtask

  always @(negedge pixel_clk) begin
    if (!resetn) begin
      raster_x = 0;
      raster_y = 0;
      sample_phase = 0;
      source_sequence = 0;
      tone_value = '0;
      pcm_valid = 1'b0;
      pcm = '0;
    end else begin
      if (raster_x == H_TOTAL-1) begin
        raster_x = 0;
        if (raster_y == V_TOTAL-1)
          raster_y = 0;
        else
          raster_y = raster_y + 1;
      end else begin
        raster_x = raster_x + 1;
      end

      if (pcm_valid && !audio_pcm_tready) begin
      end else begin
        pcm_valid = 1'b0;
        if (pcm_gen_enable) begin
          sample_phase = sample_phase + AUDIO_RATE_HZ;
          if (sample_phase >= PIXEL_CLOCK_HZ) begin
            sample_phase = sample_phase - PIXEL_CLOCK_HZ;
            tone_value = sine_1khz(source_sequence);
            pcm = {24'(~tone_value), 24'(tone_value)};
            source_sequence = source_sequence + 1;
            pcm_valid = 1'b1;
          end
        end
      end
    end
  end

  always_ff @(posedge pixel_clk or negedge resetn) begin
    if (!resetn) begin
      de_pipe <= '0;
      hs_pipe <= '1;
      vs_pipe <= '1;
    end else begin
      de_pipe[0] <= video_de_lookahead;
      hs_pipe[0] <= hsync_raw;
      vs_pipe[0] <= vsync_raw;
      for (integer stage = 1; stage < 11; stage = stage + 1) begin
        de_pipe[stage] <= de_pipe[stage-1];
        hs_pipe[stage] <= hs_pipe[stage-1];
        vs_pipe[stage] <= vs_pipe[stage-1];
      end
    end
  end

  hdmi_pcm_packet_source #(
    .AUDIO_SAMPLE_RATE_HZ(AUDIO_RATE_HZ),
    .ACR_N(6144),
    .USE_VIDEO_PROFILE_CLOCKS(1'b1),
    .VGA_PROFILE_CLOCK_HZ(PIXEL_CLOCK_HZ)
  ) audio_source (
    .pixel_clk(pixel_clk), .audio_pcm_clk(pixel_clk),
    .pixel_clock_hz(32'(PIXEL_CLOCK_HZ)), .h_total(32'(H_TOTAL)), .video_vic(8'd1),
    .pixel_aresetn(resetn), .audio_pcm_aresetn(resetn),
    .hdmi_mode_active(hdmi_mode_active), .vsync(vs_pipe[10]),
    .line_prepare(line_prepare), .second_slot_window(second_slot_window),
    .packet_active(packet_active),
    .audio_pcm_tdata(pcm), .audio_pcm_tvalid(pcm_valid), .audio_pcm_tready(audio_pcm_tready),
    .hdmi_audio_enable(hdmi_audio_enable), .audio_mute(1'b0), .audio_gain_q15(17'd32768),
    .packet_island_committed(packet_island_committed),
    .packet_ready(packet_ready), .packet_valid(packet_valid),
    .packet_cancel(packet_cancel), .packet_cancel_link(packet_cancel_link),
    .packet_header(packet_header), .packet_sub0(packet_sub0), .packet_sub1(packet_sub1),
    .packet_sub2(packet_sub2), .packet_sub3(packet_sub3),
    .audio_underflow_event(audio_underflow_event), .audio_overflow_event(audio_overflow_event)
  );

  hdmi_packet_assembler packet_assembler (
    .pixel_clk(pixel_clk), .resetn(resetn),
    .packet_valid(packet_valid), .packet_ready(packet_ready),
    .packet_cancel(packet_cancel_assembler), .packet_cancel_link(packet_cancel_link_assembler),
    .packet_start(packet_start), .packet_loaded(packet_loaded),
    .packet_loaded_avi(packet_loaded_avi), .packet_header(packet_header),
    .packet_sub0(packet_sub0), .packet_sub1(packet_sub1),
    .packet_sub2(packet_sub2), .packet_sub3(packet_sub3),
    .packet_active(packet_active), .packet_data(packet_data), .packet_done(packet_done)
  );

  assign packet_cancel_sched = packet_cancel_link |
      (packet_cancel && !(packet_loaded_avi || (packet_valid && packet_header[7:0] == 8'h82)));
  assign packet_cancel_assembler = packet_cancel && !packet_island_committed;
  assign packet_cancel_link_assembler = packet_cancel_link && !packet_island_committed;

  hdmi_line_slot_scheduler #(.VIDEO_LOOKAHEAD_CYCLES(10), .H_COUNT_WIDTH(32)) slot_scheduler (
    .pixel_clk(pixel_clk), .aresetn(resetn),
    .h_total(32'(H_TOTAL)), .h_active_size(32'(H_ACTIVE)),
    .h_sync_start(32'(H_SYNC_START)), .hsync_active_level(1'b0),
    .hdmi_mode_request(1'b1), .video_profile_valid(1'b1),
    .hdmi_mode_active(hdmi_mode_active), .packet_active(packet_active),
    .video_de_lookahead(video_de_lookahead), .video_de_delayed(de_pipe[10]),
    .hsync_delayed(hs_pipe[10]), .packet_loaded(packet_loaded),
    .packet_offer(packet_valid), .packet_cancel(packet_cancel_sched),
    .line_prepare(line_prepare), .packet_prepare_second_window(second_slot_window),
    .packet_island_committed(packet_island_committed),
    .symbol_mode(symbol_mode), .packet_start(packet_start)
  );

  always @(posedge pixel_clk) begin
    if (resetn && audio_source.g_hdmi_audio_enabled.audio_run_enable &&
        pcm_valid && audio_pcm_tready) begin
      if (accepted_count >= MAX_SAMPLES)
        $fatal(1, "tone PCM accepted-sample buffer overflow");
      expected_left[accepted_count] = pcm[23:0];
      expected_right[accepted_count] = pcm[47:24];
      accepted_count = accepted_count + 1;
    end

    if (resetn && audio_underflow_event && measurement_active)
      underflow_count = underflow_count + 1;
    if (resetn && line_prepare)
      line_prepare_count = line_prepare_count + 1;

    if (resetn && packet_start) begin
      case (packet_assembler.active_header[7:0])
        8'h01: acr_packet_count = acr_packet_count + 1;
        8'h02: sample_packet_count = sample_packet_count + 1;
      endcase
    end

    if (resetn && packet_active && symbol_mode == MODE_DATA_PAYLOAD &&
        packet_assembler.pixel_index == 0 && packet_assembler.active_header[7:0] == 8'h02) begin
      for (sample_slot = 0; sample_slot < 4; sample_slot = sample_slot + 1) begin
        if (packet_assembler.active_header[8+sample_slot]) begin
          sample_value = packet_assembler.active_sub[sample_slot][23:0];
          sample_right = packet_assembler.active_sub[sample_slot][47:24];
          if (transmitted_count >= accepted_count ||
              sample_value != expected_left[transmitted_count] ||
              sample_right != expected_right[transmitted_count])
            sequence_errors = sequence_errors + 1;

          if (measurement_active) begin
            write_u16(packet_assembler.active_sub[sample_slot][23:8]);
            write_u16(packet_assembler.active_sub[sample_slot][47:32]);
            tone_samples_written = tone_samples_written + 1;
            if (tone_previous_valid && tone_previous_negative && !sample_value[23])
              tone_zero_crossings = tone_zero_crossings + 1;
            tone_previous_negative = sample_value[23];
            tone_previous_valid = 1'b1;
          end
          transmitted_count = transmitted_count + 1;
        end
      end
    end
  end

  initial begin
    tone_file = $fopen("audio_tone_480p60_1khz.wav", "wb");
    if (tone_file == 0)
      $fatal(1, "could not create the simulated audio WAV artifact");
    write_wave_header(32'd0);

    repeat (20) @(negedge pixel_clk);
    resetn = 1'b1;
    wait (hdmi_mode_active === 1'b1);
    repeat (8) @(negedge pixel_clk);
    hdmi_audio_enable = 1'b1;
    repeat (8) @(negedge pixel_clk);
    pcm_gen_enable = 1'b1;
    repeat (10_000) @(posedge pixel_clk);
    measure_start_ns = $realtime;
    measurement_active = 1'b1;
    repeat (PIXEL_CLOCK_HZ/2) @(posedge pixel_clk);
    measurement_active = 1'b0;
    measure_end_ns = $realtime;
    measure_duration_ns = measure_end_ns - measure_start_ns;

    pcm_gen_enable = 1'b0;
    drain_timeout = 0;
    while ((transmitted_count < accepted_count || packet_active || packet_loaded) &&
           drain_timeout < 50_000) begin
      @(posedge pixel_clk);
      drain_timeout = drain_timeout + 1;
    end
    hdmi_audio_enable = 1'b0;

    if (transmitted_count != accepted_count)
      $fatal(1, "tone samples lost: accepted=%0d transmitted=%0d", accepted_count, transmitted_count);
    if (sequence_errors != 0 || underflow_count != 0)
      $fatal(1, "tone packet stream corrupted: sequence=%0d underflow=%0d", sequence_errors, underflow_count);
    if (tone_samples_written < 23_000)
      $fatal(1, "too few audio tone samples were captured: %0d", tone_samples_written);

    actual_fs_hz = tone_samples_written * 1.0e9 / measure_duration_ns;
    actual_tone_hz = tone_zero_crossings * 1.0e9 / measure_duration_ns;
    if (actual_tone_hz < (actual_fs_hz / 48.0) * 0.995 ||
        actual_tone_hz > (actual_fs_hz / 48.0) * 1.005)
      $fatal(1, "simulated tone frequency %.3f Hz does not match the 1 kHz sample sequence", actual_tone_hz);

    tone_data_bytes = tone_samples_written * 4;
    $fflush(tone_file);
    if ($fseek(tone_file, 4, 0) != 0)
      $fatal(1, "could not seek WAV RIFF size field");
    write_u32(32'(36 + tone_data_bytes));
    if ($fseek(tone_file, 40, 0) != 0)
      $fatal(1, "could not seek WAV data size field");
    write_u32(32'(tone_data_bytes));
    $fclose(tone_file);

    $display("AUDIO_TONE_RESULT samples=%0d accepted=%0d Fs_actual=%0.3f Hz tone=%0.3f Hz crossings=%0d underflow=%0d sequence_errors=%0d line_prepares=%0d",
             tone_samples_written,accepted_count,actual_fs_hz,actual_tone_hz,
             tone_zero_crossings,underflow_count,sequence_errors,line_prepare_count);
    $display("AUDIO_TONE_PASS: 480p60 1 kHz PCM sine survived source, packetizer and scheduler");
    $display("TEST_PASS: tb_hdmi_cts730_tone_480p60");
    $finish;
  end
endmodule
