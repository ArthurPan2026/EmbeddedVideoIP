`timescale 1ns/1ps
module tb_hdmi_cts730_measure #(
  parameter integer PROFILE=0,
  parameter integer AUDIO_RATE_HZ=48_000,
  parameter integer MEASURE_TENTHS=
      ((PROFILE==0) && (AUDIO_RATE_HZ==48_000)) ? 101 : 21,
  parameter bit SPREAD_PACKET_SLOTS=1'b1,
  parameter bit USE_PHASE_PACKETIZER=1'b0,
  parameter bit REQUIRE_TWO_THIRDS=1'b0
);
  localparam integer PCLK = (PROFILE==0) ? 25_169_492 :
                            ((PROFILE==1 || PROFILE==2) ? 74_250_000 : 148_500_000);
  localparam integer H_TOTAL = (PROFILE==0) ? 800 : (PROFILE==1) ? 1650 : 2200;
  localparam integer H_ACTIVE = (PROFILE==0) ? 640 : (PROFILE==1) ? 1280 : 1920;
  localparam integer H_SYNC_START = (PROFILE==0) ? 656 : (PROFILE==1) ? 1390 : 2008;
  localparam integer H_SYNC_WIDTH = (PROFILE==0) ? 96 : (PROFILE==1) ? 40 : 44;
  localparam logic HSYNC_ACTIVE_LEVEL = (PROFILE==0) ? 1'b0 : 1'b1;
  localparam logic [7:0] VIDEO_VIC = (PROFILE==0) ? 8'd1 :
                                      (PROFILE==1) ? 8'd4 :
                                      (PROFILE==2) ? 8'd34 : 8'd16;
  localparam integer V_TOTAL = (PROFILE==0) ? 525 : (PROFILE==1) ? 750 : 1125;
  localparam integer V_ACTIVE = (PROFILE==0) ? 480 : (PROFILE==1) ? 720 : 1080;
  localparam integer V_SYNC_START = (PROFILE==0) ? 490 : (PROFILE==1) ? 725 : 1084;
  localparam integer V_SYNC_WIDTH = (PROFILE==0) ? 2 : 5;
  localparam logic VSYNC_ACTIVE_LEVEL = (PROFILE==0) ? 1'b0 : 1'b1;
  localparam integer AUDIO_RATE = AUDIO_RATE_HZ;
  localparam integer ACR_N =
      (AUDIO_RATE_HZ == 32_000) ? 4_096 :
      (AUDIO_RATE_HZ == 44_100) ? 6_272 :
      (AUDIO_RATE_HZ == 88_200) ? 12_544 :
      (AUDIO_RATE_HZ == 176_400) ? 25_088 :
      (AUDIO_RATE_HZ == 96_000) ? 12_288 :
      (AUDIO_RATE_HZ == 192_000) ? 24_576 : 6_144;
  localparam integer ACR_PACKET_RATE_HZ = (128 * AUDIO_RATE) / ACR_N;
  localparam longint unsigned MEASURE_CYCLES =
      (64'(PCLK) * 64'(MEASURE_TENTHS)) / 64'd10;
  localparam integer MAX_SAMPLES = 550_000;
  localparam logic [2:0] MODE_DATA_PAYLOAD = 3'd6;

  logic pixel_clk=0, resetn=0, hdmi_audio_enable=0, pcm_gen_enable=0;
  integer line_x=0, line_y=0, sample_phase=0, source_sequence=1, cycles=0;
  logic [47:0] pcm=0;
  logic pcm_valid=0;
  logic [10:0] de_pipe=0, hs_pipe=11'h7ff, vs_pipe=0;
  wire video_de_lookahead = (line_x < H_ACTIVE) && (line_y < V_ACTIVE);
  wire hsync_pulse = (line_x >= H_SYNC_START) && (line_x < H_SYNC_START + H_SYNC_WIDTH);
  wire hsync_raw = HSYNC_ACTIVE_LEVEL ? hsync_pulse : !hsync_pulse;
  wire vsync_pulse = (line_y >= V_SYNC_START) && (line_y < V_SYNC_START + V_SYNC_WIDTH);
  wire vsync_raw = VSYNC_ACTIVE_LEVEL ? vsync_pulse : !vsync_pulse;
  wire hdmi_mode_active, line_prepare, second_slot_window, packet_island_committed, packet_start;
  wire [2:0] symbol_mode;
  wire packet_valid, packet_ready, packet_cancel, packet_cancel_link;
  wire packet_loaded, packet_loaded_avi, packet_active, packet_done;
  wire packet_cancel_sched, packet_cancel_assembler, packet_cancel_link_assembler;
  wire [23:0] packet_header;
  wire [55:0] packet_sub0, packet_sub1, packet_sub2, packet_sub3;
  wire [8:0] packet_data;
  wire audio_pcm_tready, audio_underflow_event, audio_overflow_event;

  integer accepted_ids [0:MAX_SAMPLES-1];
  integer accepted_count=0, accepted_measure_count=0, transmit_read=0, input_drop_count=0;
  integer sample_packet_starts=0, acr_packet_starts=0, info_packet_starts=0, avi_packet_starts=0;
  integer measured_sample_packets=0, packet_samples_1=0, packet_samples_2=0;
  integer packet_samples_3=0, packet_samples_4=0, secondary_sample_packets=0;
  integer samples_in_packet=0;
  integer frame_marker_errors=0;
  integer completed_packets=0, line_prepare_count=0, line_prepare_measure_count=0, underflow_count=0;
  longint signed vga_credit=0;
  integer acr_measure_count=0, drain_timeout=0, acr_value_errors=0;
  integer observed_n, observed_cts;
  real acr_cts_sum=0.0, cts_mean_ppm, cts_expected_mean;
  integer max_packet_gap_cycles=0, last_sample_packet_cycle=-1;
  integer tx_count=0, total_tx_count=0, sequence_errors=0;
  logic measurement_active=0;
  real tx_time_ns [0:MAX_SAMPLES-1];
  integer tx_sample_id [0:MAX_SAMPLES-1];
  real acr_tx_time_ns [0:20000];
  real measure_start_ns=0.0, measure_end_ns=0.0, measure_duration_ns=0.0;
  real nominal_step_ns, deviation_ns, min_deviation_ns, max_deviation_ns;
  real peak_deviation_ns, actual_fs_hz, allowed_jitter_ns;
  real acr_mean_interval_ns, acr_actual_rate_hz, acr_expected_rate_hz, acr_rate_ppm;
  integer i, sample_slot, sample_value, gap_cycles;
  integer expected_left;
  integer trace_fd=0, trace_first_sample=0;
  localparam longint unsigned CTS_DENOM = 64'd128 * 64'(AUDIO_RATE);
  localparam longint unsigned EXPECTED_CTS =
      ((64'(PCLK) * 64'(ACR_N)) + (CTS_DENOM / 2)) / CTS_DENOM;

  always begin #(500_000_000.0 / PCLK); pixel_clk = ~pixel_clk; end
  always @(negedge pixel_clk) begin
    if (!resetn) begin
      line_x = 0;
      line_y = 0;
      sample_phase = 0;
      source_sequence = 1;
      pcm_valid = 0;
      pcm = 0;
    end else begin
      if (line_x == H_TOTAL-1) begin
        line_x = 0;
        if (line_y == V_TOTAL-1) line_y = 0;
        else line_y = line_y + 1;
      end else line_x = line_x + 1;
      pcm_valid = 0;
      if (pcm_gen_enable) begin
        sample_phase = sample_phase + AUDIO_RATE;
        if (sample_phase >= PCLK) begin
          sample_phase = sample_phase - PCLK;
          pcm = {24'(~source_sequence),24'(source_sequence)};
          source_sequence = source_sequence + 1;
          pcm_valid = 1;
        end
      end
    end
  end

  always_ff @(posedge pixel_clk or negedge resetn) begin
    if (!resetn) begin
      de_pipe <= '0;
      hs_pipe <= {11{~HSYNC_ACTIVE_LEVEL}};
      vs_pipe <= {11{~VSYNC_ACTIVE_LEVEL}};
    end else begin
      de_pipe[0] <= video_de_lookahead;
      hs_pipe[0] <= hsync_raw;
      vs_pipe[0] <= vsync_raw;
      for (integer k=1; k<11; k=k+1) begin
        de_pipe[k] <= de_pipe[k-1];
        hs_pipe[k] <= hs_pipe[k-1];
        vs_pipe[k] <= vs_pipe[k-1];
      end
    end
  end

  hdmi_pcm_packet_source #(
    .AUDIO_SAMPLE_RATE_HZ(AUDIO_RATE), .FIFO_ADDR_WIDTH(4),
    .ACR_N(ACR_N),
    .USE_PACKET_PHASE_CREDIT(USE_PHASE_PACKETIZER),
    .USE_VIDEO_PROFILE_CLOCKS(1'b1), .VGA_PROFILE_CLOCK_HZ(25_169_492)
  ) audio_source (
    .pixel_clk(pixel_clk), .audio_pcm_clk(pixel_clk),
    .pixel_clock_hz(32'(PCLK)), .h_total(32'(H_TOTAL)), .video_vic(VIDEO_VIC),
    .pixel_aresetn(resetn), .audio_pcm_aresetn(resetn),
    .hdmi_mode_active(hdmi_mode_active), .vsync(vs_pipe[10]),
    .line_prepare(line_prepare), .second_slot_window(second_slot_window),
    .packet_island_committed(packet_island_committed),
    .packet_active(packet_active),
    .audio_pcm_tdata(pcm), .audio_pcm_tvalid(pcm_valid), .audio_pcm_tready(audio_pcm_tready),
    .hdmi_audio_enable(hdmi_audio_enable), .audio_mute(1'b0), .audio_gain_q15(17'd32768),
    .packet_ready(packet_ready), .packet_valid(packet_valid),
    .packet_cancel(packet_cancel), .packet_cancel_link(packet_cancel_link),
    .packet_header(packet_header), .packet_sub0(packet_sub0), .packet_sub1(packet_sub1),
    .packet_sub2(packet_sub2), .packet_sub3(packet_sub3),
    .audio_underflow_event(audio_underflow_event), .audio_overflow_event(audio_overflow_event)
  );

  hdmi_packet_assembler packet_assembler (
    .pixel_clk(pixel_clk), .resetn(resetn),
    .packet_valid(packet_valid), .packet_ready(packet_ready),
    .packet_cancel(packet_cancel_assembler),
    .packet_cancel_link(packet_cancel_link_assembler),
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

  hdmi_line_slot_scheduler #(.VIDEO_LOOKAHEAD_CYCLES(10),
    .SPREAD_PACKET_SLOTS(SPREAD_PACKET_SLOTS), .H_COUNT_WIDTH(32)) slot_scheduler (
    .pixel_clk(pixel_clk), .aresetn(resetn),
    .h_total(32'(H_TOTAL)), .h_active_size(32'(H_ACTIVE)), .h_sync_start(32'(H_SYNC_START)),
    .hsync_active_level(HSYNC_ACTIVE_LEVEL), .hdmi_mode_request(1'b1), .video_profile_valid(1'b1),
    .hdmi_mode_active(hdmi_mode_active), .packet_active(packet_active),
    .video_de_lookahead(video_de_lookahead), .video_de_delayed(de_pipe[10]),
    .hsync_delayed(hs_pipe[10]), .packet_loaded(packet_loaded),
    .packet_offer(packet_valid), .packet_cancel(packet_cancel_sched),
    .line_prepare(line_prepare),
    .packet_prepare_second_window(second_slot_window),
    .packet_island_committed(packet_island_committed),
    .symbol_mode(symbol_mode), .packet_start(packet_start)
  );

  always @(posedge pixel_clk) begin
    if (resetn) begin
      cycles = cycles + 1;
      if (line_prepare) begin
        line_prepare_count = line_prepare_count + 1;
        if (measurement_active) line_prepare_measure_count = line_prepare_measure_count + 1;
      end
      if (audio_source.g_hdmi_audio_enabled.audio_run_enable && pcm_valid && audio_pcm_tready) begin
        accepted_ids[accepted_count] = pcm[23:0];
        accepted_count = accepted_count + 1;
        if (measurement_active) accepted_measure_count = accepted_measure_count + 1;
      end
      if (audio_source.g_hdmi_audio_enabled.audio_run_enable && pcm_valid && !audio_pcm_tready)
        input_drop_count = input_drop_count + 1;
      if (measurement_active && audio_underflow_event) underflow_count = underflow_count + 1;
      if (packet_done) completed_packets = completed_packets + 1;
      if (packet_start) begin
        case (packet_assembler.active_header[7:0])
          8'h01: acr_packet_starts = acr_packet_starts + 1;
          8'h02: sample_packet_starts = sample_packet_starts + 1;
          8'h82: avi_packet_starts = avi_packet_starts + 1;
          8'h84: info_packet_starts = info_packet_starts + 1;
        endcase
      end
      // HDMI Spec Figure 5-4 maps the four sample subpackets in parallel.
      // CTS 7-30 timestamps each valid sample at its first payload character.
      if (packet_active && symbol_mode == MODE_DATA_PAYLOAD && packet_assembler.pixel_index == 0) begin
        if (packet_assembler.active_header[7:0] == 8'h01) begin
          observed_n = {packet_assembler.active_sub[0][35:32],
                        packet_assembler.active_sub[0][47:40],
                        packet_assembler.active_sub[0][55:48]};
          observed_cts = {packet_assembler.active_sub[0][11:8],
                          packet_assembler.active_sub[0][23:16],
                          packet_assembler.active_sub[0][31:24]};
          if (PROFILE==0) begin
            // Check every prefix, including packets before the timed window.
            vga_credit = vga_credit + 1485000000/ACR_PACKET_RATE_HZ -
                         59 * longint'(observed_cts);
            if (observed_n !== ACR_N || $isunknown(observed_cts) ||
                vga_credit<0 || vga_credit>=59)
              acr_value_errors = acr_value_errors + 1;
          end else if (observed_n !== ACR_N || observed_cts !== EXPECTED_CTS)
            acr_value_errors = acr_value_errors + 1;
          if (measurement_active && acr_measure_count < 20000) begin
            acr_tx_time_ns[acr_measure_count] = $realtime;
            acr_cts_sum = acr_cts_sum + observed_cts;
            acr_measure_count = acr_measure_count + 1;
          end
        end
        if (packet_assembler.active_header[7:0] == 8'h02) begin
        if (measurement_active) begin
          samples_in_packet = 0;
          for (sample_slot=0; sample_slot<4; sample_slot=sample_slot+1)
            if (packet_assembler.active_header[8+sample_slot])
              samples_in_packet = samples_in_packet + 1;
          trace_first_sample = transmit_read;
          $fwrite(trace_fd,"%0.3f,%02h,%0d,%0d,%02h,%0d\n",$realtime,
                  packet_assembler.active_header[7:0],samples_in_packet,
                  trace_first_sample,packet_assembler.active_header[23:16],
                  slot_scheduler.phase_count);
          measured_sample_packets = measured_sample_packets + 1;
          case (samples_in_packet)
            1: packet_samples_1 = packet_samples_1 + 1;
            2: packet_samples_2 = packet_samples_2 + 1;
            3: packet_samples_3 = packet_samples_3 + 1;
            4: packet_samples_4 = packet_samples_4 + 1;
          endcase
          if (slot_scheduler.phase_count >= slot_scheduler.second_island_start_count)
            secondary_sample_packets = secondary_sample_packets + 1;
        end
        if (last_sample_packet_cycle >= 0) begin
          gap_cycles = cycles - last_sample_packet_cycle;
          if (gap_cycles > max_packet_gap_cycles) max_packet_gap_cycles = gap_cycles;
        end
        last_sample_packet_cycle = cycles;
        for (sample_slot=0; sample_slot<4; sample_slot=sample_slot+1) begin
          if (packet_assembler.active_header[8+sample_slot]) begin
            sample_value = packet_assembler.active_sub[sample_slot][23:0];
            if (packet_assembler.active_header[20+sample_slot] !==
                ((transmit_read % 192) == 0))
              frame_marker_errors = frame_marker_errors + 1;
            if (transmit_read >= accepted_count) begin
              sequence_errors = sequence_errors + 1;
            end else begin
              expected_left = accepted_ids[transmit_read] & 24'hffffff;
              if (sample_value != expected_left ||
                  packet_assembler.active_sub[sample_slot][47:24] !== 24'(~expected_left))
                sequence_errors = sequence_errors + 1;
            end
            transmit_read = transmit_read + 1;
            total_tx_count = total_tx_count + 1;
            if (measurement_active) begin
              tx_time_ns[tx_count] = $realtime;
              tx_sample_id[tx_count] = sample_value;
              tx_count = tx_count + 1;
            end
          end
        end
        end
      end
    end
  end

  always @(posedge pixel_clk)
    if (resetn && measurement_active && ((cycles % PCLK) == 0))
      $display("MEASURE_PROGRESS profile=%0d t_s=%0.3f tx=%0d ACR=%0d accepted=%0d",
        PROFILE,$realtime/1.0e9,tx_count,acr_measure_count,accepted_count);

  initial begin
    trace_fd = $fopen("cts730_packet_trace.csv","w");
    if (trace_fd == 0) $fatal(1,"unable to open CTS 7-30 packet trace");
    $fwrite(trace_fd,"time_ns,packet_type,samples,first_tx_sample,b_marker_mask,phase_count\n");
    repeat (20) @(negedge pixel_clk);
    resetn = 1'b1;
    wait (hdmi_mode_active === 1'b1);
    repeat (8) @(negedge pixel_clk);
    hdmi_audio_enable = 1'b1;
    pcm_gen_enable = 1'b1;
    repeat (10_000) @(negedge pixel_clk);
    measure_start_ns = $realtime;
    measurement_active = 1'b1;
    repeat (MEASURE_CYCLES) @(negedge pixel_clk);
    measurement_active = 1'b0;
    measure_end_ns = $realtime;
    measure_duration_ns = measure_end_ns - measure_start_ns;

    pcm_gen_enable = 1'b0;
    drain_timeout = 0;
    while ((transmit_read < accepted_count || packet_active || packet_loaded) && drain_timeout < 50_000) begin
      @(posedge pixel_clk);
      drain_timeout = drain_timeout + 1;
    end
    hdmi_audio_enable = 1'b0;
    $fwrite(trace_fd,"META,%0.3f,%0.3f,%0d,%0d\n",
            measure_start_ns,measure_end_ns,tx_count,accepted_measure_count);
    $fclose(trace_fd);

    if (measure_duration_ns < 2.0e9)
      $fatal(1,"CTS measurement window is shorter than 2 seconds: %.6f s",
             measure_duration_ns/1.0e9);
    if (tx_count < ((AUDIO_RATE * MEASURE_TENTHS * 9) / 100))
      $fatal(1,"insufficient transmitted samples for %0d Hz over %.3f s: %0d",
             AUDIO_RATE,measure_duration_ns/1.0e9,tx_count);
    // Fs_actual is the CTS sample count n divided by the complete measured Ts.
    actual_fs_hz = 1.0e9 * tx_count / measure_duration_ns;
    nominal_step_ns = measure_duration_ns / tx_count;
    min_deviation_ns = 0.0;
    max_deviation_ns = 0.0;
    for (i=0; i<tx_count; i=i+1) begin
      deviation_ns = (tx_time_ns[i] - tx_time_ns[0]) - i*nominal_step_ns;
      if (deviation_ns < min_deviation_ns) min_deviation_ns = deviation_ns;
      if (deviation_ns > max_deviation_ns) max_deviation_ns = deviation_ns;
    end
    peak_deviation_ns = (max_deviation_ns - min_deviation_ns) / 2.0;
    allowed_jitter_ns = 1.0e9 * H_TOTAL / PCLK + 1.0e9 / actual_fs_hz;
    if (acr_measure_count > 1) begin
      acr_mean_interval_ns = (acr_tx_time_ns[acr_measure_count-1] - acr_tx_time_ns[0]) / (acr_measure_count-1);
      acr_actual_rate_hz = 1.0e9 / acr_mean_interval_ns;
      acr_expected_rate_hz = 128.0 * actual_fs_hz / ACR_N;
      acr_rate_ppm = ((acr_actual_rate_hz / acr_expected_rate_hz) - 1.0) * 1.0e6;
    end else begin
      acr_mean_interval_ns = 0.0;
      acr_actual_rate_hz = 0.0;
      acr_expected_rate_hz = 128.0 * actual_fs_hz / ACR_N;
      acr_rate_ppm = 0.0;
    end
    if (acr_measure_count > 1) begin
      cts_expected_mean = (PROFILE==0 ? 1485000000.0/59.0 : 1.0*PCLK) * ACR_N /
                          (128.0 * actual_fs_hz);
      cts_mean_ppm = ((acr_cts_sum / acr_measure_count) / cts_expected_mean - 1.0) * 1.0e6;
    end else begin
      cts_expected_mean = 0.0;
      cts_mean_ppm = 0.0;
    end
    $display("CTS730_RESULT PROFILE=%0d VIC=%0d SLOT_SPREAD=%0d PCLK=%0d H_TOTAL=%0d AUDIO_RATE=%0d N=%0d EXPECTED_CTS=%0d Ts_s=%0.6f n=%0d Fs_actual_Hz=%0.3f accepted_total=%0d accepted_in_Ts=%0d transmitted_in_Ts=%0d transmitted_total=%0d pending=%0d ACR_in_Ts=%0d ACR_total=%0d ACR_mean_interval_us=%0.6f ACR_actual_Hz=%0.6f ACR_expected_Hz=%0.6f ACR_rate_ppm=%0.3f CTS_mean_ppm=%0.3f ACR_value_errors=%0d AVI=%0d AudioInfo=%0d underflow=%0d input_drop=%0d seq_errors=%0d frame_marker_errors=%0d maxgap_cycles=%0d line_prepares=%0d sample_packets=%0d packet_samples_1=%0d packet_samples_2=%0d packet_samples_3=%0d packet_samples_4=%0d secondary_sample_packets=%0d Tmin_us=%0.6f Tmax_us=%0.6f peak_deviation_us=%0.6f limit_us=%0.6f drain_timeout=%0d",
      PROFILE,VIDEO_VIC,SPREAD_PACKET_SLOTS,PCLK,H_TOTAL,AUDIO_RATE,ACR_N,EXPECTED_CTS,
      measure_duration_ns/1.0e9,tx_count,actual_fs_hz,accepted_count,accepted_measure_count,
      tx_count,total_tx_count,accepted_count-transmit_read,acr_measure_count,acr_packet_starts,
      acr_mean_interval_ns/1000.0,acr_actual_rate_hz,acr_expected_rate_hz,acr_rate_ppm,cts_mean_ppm,acr_value_errors,
       avi_packet_starts,info_packet_starts,underflow_count,input_drop_count,sequence_errors,frame_marker_errors,max_packet_gap_cycles,line_prepare_measure_count,
      measured_sample_packets,packet_samples_1,packet_samples_2,packet_samples_3,packet_samples_4,secondary_sample_packets,
      min_deviation_ns/1000.0,max_deviation_ns/1000.0,peak_deviation_ns/1000.0,allowed_jitter_ns/1000.0,drain_timeout);
    if (peak_deviation_ns > allowed_jitter_ns)
      $fatal(1,"CTS 7-30 failure: abs(Tmax-Tmin)/2 %.6f us must be <= T_H-line + T_audio-sample %.6f us",
             peak_deviation_ns/1000.0,allowed_jitter_ns/1000.0);
    if (REQUIRE_TWO_THIRDS && (3.0*peak_deviation_ns >= 2.0*allowed_jitter_ns))
      $fatal(1,"project timing target failure: peak %.6f us must be < 2/3 of %.6f us",
             peak_deviation_ns/1000.0,allowed_jitter_ns/1000.0);
    if (acr_value_errors != 0)
      $fatal(1,"CTS 7-29 N/CTS packet value errors: %0d",acr_value_errors);
    if (acr_measure_count < ((MEASURE_TENTHS * ACR_PACKET_RATE_HZ * 9) / 100))
      $fatal(1,"CTS 7-29 too few N/CTS updates for %0d Hz ACR cadence: %0d",
             ACR_PACKET_RATE_HZ,acr_measure_count);
    if ((cts_mean_ppm > 100.0) || (cts_mean_ppm < -100.0))
      $fatal(1,"CTS 7-29 average CTS error %.3f ppm exceeds 100 ppm",cts_mean_ppm);
    if ((acr_rate_ppm > 2000.0) || (acr_rate_ppm < -2000.0))
      $fatal(1,"CTS 7-29 mean CTS interval error %.3f ppm exceeds 2000 ppm",acr_rate_ppm);
    if (underflow_count != 0 || input_drop_count != 0 || sequence_errors != 0 ||
        frame_marker_errors != 0 ||
        accepted_count != transmit_read || drain_timeout >= 50_000)
      $fatal(1,"PCM continuity failure: underflow=%0d input_drop=%0d sequence=%0d frame_marker=%0d pending=%0d timeout=%0d",
             underflow_count,input_drop_count,sequence_errors,frame_marker_errors,accepted_count-transmit_read,drain_timeout);
    $display("CTS730_PASS: profile=%0d VIC=%0d peak_us=%.6f limit_us=%.6f CTS_mean_ppm=%.3f ACR_interval_ppm=%.3f",
             PROFILE,VIDEO_VIC,peak_deviation_ns/1000.0,allowed_jitter_ns/1000.0,
             cts_mean_ppm,acr_rate_ppm);
    $finish;
  end
endmodule

module tb_hdmi_cts730_vic1_10s;
  tb_hdmi_cts730_measure #(.PROFILE(0), .AUDIO_RATE_HZ(48_000), .MEASURE_TENTHS(101)) test();
endmodule

module tb_hdmi_cts730_vic1_32k_2s;
  tb_hdmi_cts730_measure #(.PROFILE(0), .AUDIO_RATE_HZ(32_000), .MEASURE_TENTHS(21)) test();
endmodule

module tb_hdmi_cts730_vic1_44k1_2s;
  tb_hdmi_cts730_measure #(.PROFILE(0), .AUDIO_RATE_HZ(44_100), .MEASURE_TENTHS(21)) test();
endmodule

module tb_hdmi_cts730_vic1_96k_2s;
  tb_hdmi_cts730_measure #(.PROFILE(0), .AUDIO_RATE_HZ(96_000), .MEASURE_TENTHS(21)) test();
endmodule

module tb_hdmi_cts730_vic1_192k_2s_fixed;
  tb_hdmi_cts730_measure #(.PROFILE(0), .AUDIO_RATE_HZ(192_000),
    .MEASURE_TENTHS(21), .SPREAD_PACKET_SLOTS(1'b0)) test();
endmodule

module tb_hdmi_cts730_vic1_192k_2s_spread;
  tb_hdmi_cts730_measure #(.PROFILE(0), .AUDIO_RATE_HZ(192_000),
    .MEASURE_TENTHS(21), .SPREAD_PACKET_SLOTS(1'b1)) test();
endmodule

module tb_hdmi_cts730_vic1_48k_2s_fixed;
  tb_hdmi_cts730_measure #(.PROFILE(0), .AUDIO_RATE_HZ(48_000),
    .MEASURE_TENTHS(21), .SPREAD_PACKET_SLOTS(1'b0)) test();
endmodule

module tb_hdmi_cts730_vic1_48k_2s_spread;
  tb_hdmi_cts730_measure #(.PROFILE(0), .AUDIO_RATE_HZ(48_000),
    .MEASURE_TENTHS(21), .SPREAD_PACKET_SLOTS(1'b1)) test();
endmodule

module tb_hdmi_cts730_vic1_192k_2s;
  tb_hdmi_cts730_measure #(.PROFILE(0), .AUDIO_RATE_HZ(192_000), .MEASURE_TENTHS(21)) test();
endmodule

module tb_hdmi_cts730_vic4_2s;
  tb_hdmi_cts730_measure #(.PROFILE(1)) test();
endmodule

module tb_hdmi_cts730_vic34_2s;
  tb_hdmi_cts730_measure #(.PROFILE(2)) test();
endmodule

module tb_hdmi_cts730_vic16_2s;
  tb_hdmi_cts730_measure #(.PROFILE(3)) test();
endmodule

module tb_hdmi_cts730_vic1_32k_2s_phase;
  tb_hdmi_cts730_measure #(.PROFILE(0), .AUDIO_RATE_HZ(32_000), .MEASURE_TENTHS(21),
    .SPREAD_PACKET_SLOTS(1'b1), .USE_PHASE_PACKETIZER(1'b1),
    .REQUIRE_TWO_THIRDS(1'b1)) test();
endmodule

module tb_hdmi_cts730_vic1_44k1_2s_phase;
  tb_hdmi_cts730_measure #(.PROFILE(0), .AUDIO_RATE_HZ(44_100), .MEASURE_TENTHS(21),
    .SPREAD_PACKET_SLOTS(1'b1), .USE_PHASE_PACKETIZER(1'b1),
    .REQUIRE_TWO_THIRDS(1'b1)) test();
endmodule

module tb_hdmi_cts730_vic1_48k_2s_phase;
  tb_hdmi_cts730_measure #(.PROFILE(0), .AUDIO_RATE_HZ(48_000), .MEASURE_TENTHS(21),
    .SPREAD_PACKET_SLOTS(1'b1), .USE_PHASE_PACKETIZER(1'b1),
    .REQUIRE_TWO_THIRDS(1'b1)) test();
endmodule

module tb_hdmi_cts730_vic1_96k_2s_phase;
  tb_hdmi_cts730_measure #(.PROFILE(0), .AUDIO_RATE_HZ(96_000), .MEASURE_TENTHS(21),
    .SPREAD_PACKET_SLOTS(1'b1), .USE_PHASE_PACKETIZER(1'b1),
    .REQUIRE_TWO_THIRDS(1'b1)) test();
endmodule

module tb_hdmi_cts730_vic1_192k_2s_phase;
  tb_hdmi_cts730_measure #(.PROFILE(0), .AUDIO_RATE_HZ(192_000), .MEASURE_TENTHS(21),
    .SPREAD_PACKET_SLOTS(1'b1), .USE_PHASE_PACKETIZER(1'b1),
    .REQUIRE_TWO_THIRDS(1'b1)) test();
endmodule

module tb_hdmi_cts730_vic1_10s_48k_phase;
  tb_hdmi_cts730_measure #(.PROFILE(0), .AUDIO_RATE_HZ(48_000), .MEASURE_TENTHS(101),
    .SPREAD_PACKET_SLOTS(1'b1), .USE_PHASE_PACKETIZER(1'b1),
    .REQUIRE_TWO_THIRDS(1'b1)) test();
endmodule

module tb_hdmi_cts730_vic4_192k_2s_phase;
  tb_hdmi_cts730_measure #(.PROFILE(1), .AUDIO_RATE_HZ(192_000), .MEASURE_TENTHS(21),
    .SPREAD_PACKET_SLOTS(1'b1), .USE_PHASE_PACKETIZER(1'b1),
    .REQUIRE_TWO_THIRDS(1'b1)) test();
endmodule

module tb_hdmi_cts730_vic34_192k_2s_phase;
  tb_hdmi_cts730_measure #(.PROFILE(2), .AUDIO_RATE_HZ(192_000), .MEASURE_TENTHS(21),
    .SPREAD_PACKET_SLOTS(1'b1), .USE_PHASE_PACKETIZER(1'b1),
    .REQUIRE_TWO_THIRDS(1'b1)) test();
endmodule

module tb_hdmi_cts730_vic16_192k_2s_phase;
  tb_hdmi_cts730_measure #(.PROFILE(3), .AUDIO_RATE_HZ(192_000), .MEASURE_TENTHS(21),
    .SPREAD_PACKET_SLOTS(1'b1), .USE_PHASE_PACKETIZER(1'b1),
    .REQUIRE_TWO_THIRDS(1'b1)) test();
endmodule
