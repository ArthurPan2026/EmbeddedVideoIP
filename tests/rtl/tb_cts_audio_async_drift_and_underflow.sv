`timescale 1ns/1ps
module tb_cts_audio_async_drift_and_underflow;
  localparam integer PCLK = 25_178_571;
  localparam integer H_TOTAL = 800, H_ACTIVE = 640;
  localparam integer H_SYNC_START = 656, H_SYNC_WIDTH = 96;
  localparam integer V_TOTAL = 525, V_ACTIVE = 480;
  localparam integer V_SYNC_START = 490, V_SYNC_WIDTH = 2;
  localparam logic HSYNC_ACTIVE_LEVEL = 1'b0, VSYNC_ACTIVE_LEVEL = 1'b0;
  localparam logic [7:0] VIDEO_VIC = 8'd1;
  localparam integer AUDIO_RATE = 48_000, ACR_N = 6144;
  localparam integer EXPECTED_CTS = 25_179;
  localparam integer DRIFT_SAMPLES = 2048;

  logic pixel_clk = 1'b0, audio_pcm_clk = 1'b0;
  logic resetn = 1'b0, hdmi_audio_enable = 1'b0;
  integer line_x = 0, line_y = 0;
  logic [47:0] pcm = '0;
  logic pcm_valid = 1'b0;
  logic [10:0] de_pipe = '0, hs_pipe = '1, vs_pipe = '1;
  wire video_de_lookahead = (line_x < H_ACTIVE) && (line_y < V_ACTIVE);
  wire hsync_pulse = (line_x >= H_SYNC_START) && (line_x < H_SYNC_START + H_SYNC_WIDTH);
  wire hsync_raw = HSYNC_ACTIVE_LEVEL ? hsync_pulse : !hsync_pulse;
  wire vsync_pulse = (line_y >= V_SYNC_START) && (line_y < V_SYNC_START + V_SYNC_WIDTH);
  wire vsync_raw = VSYNC_ACTIVE_LEVEL ? vsync_pulse : !vsync_pulse;
  wire hdmi_mode_active, line_prepare, second_slot_window, packet_island_committed, packet_start;
  wire [2:0] symbol_mode;
  wire packet_valid, packet_ready, packet_cancel, packet_cancel_link, packet_is_avi_offer;
  wire symbol_payload_active;
  wire packet_loaded, packet_loaded_avi, packet_active, packet_done;
  wire packet_cancel_sched, packet_cancel_assembler, packet_cancel_link_assembler;
  wire [23:0] packet_header;
  wire [55:0] packet_sub0, packet_sub1, packet_sub2, packet_sub3;
  wire [8:0] packet_data;
  wire audio_pcm_tready, audio_underflow_event, audio_overflow_event;

  integer accepted_count = 0, transmitted_count = 0, acr_count = 0;
  integer underflow_count = 0, full_stall_cycles = 0;
  realtime accept_time [1:8192], sample_tx_time [1:8192];
  wire fifo_full = audio_source.g_hdmi_audio_enabled.fifo_wr_full;
  wire fifo_empty = audio_source.g_hdmi_audio_enabled.fifo_rd_empty;

  always begin #(500_000_000.0 / PCLK); pixel_clk = ~pixel_clk; end
  always @(negedge pixel_clk) begin
    if (!resetn) begin
      line_x = 0;
      line_y = 0;
    end else begin
      if (line_x == H_TOTAL-1) begin
        line_x = 0;
        if (line_y == V_TOTAL-1) line_y = 0;
        else line_y = line_y + 1;
      end else line_x = line_x + 1;
    end
  end

  always #50 audio_pcm_clk = ~audio_pcm_clk;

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
    .AUDIO_SAMPLE_RATE_HZ(AUDIO_RATE), .FIFO_ADDR_WIDTH(4), .ACR_N(ACR_N),
    .USE_PACKET_PHASE_CREDIT(1'b1),
    .USE_VIDEO_PROFILE_CLOCKS(1'b1), .VGA_PROFILE_CLOCK_HZ(PCLK)
  ) audio_source (
    .pixel_clk(pixel_clk), .audio_pcm_clk(audio_pcm_clk),
    .pixel_clock_hz(32'(PCLK)), .h_total(32'(H_TOTAL)), .video_vic(VIDEO_VIC),
    .output_color_ycbcr(1'b0),
    .pixel_aresetn(resetn), .audio_pcm_aresetn(resetn),
    .hdmi_mode_active(hdmi_mode_active), .vsync(vs_pipe[10]),
    .line_prepare(line_prepare), .second_slot_window(second_slot_window),
    .packet_island_committed(packet_island_committed), .packet_active(packet_active),
    .audio_pcm_tdata(pcm), .audio_pcm_tvalid(pcm_valid), .audio_pcm_tready(audio_pcm_tready),
    .hdmi_audio_enable(hdmi_audio_enable), .audio_mute(1'b0), .audio_gain_q15(17'd32768),
    .packet_ready(packet_ready), .packet_valid(packet_valid), .packet_is_avi_offer(packet_is_avi_offer),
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
      (packet_cancel && !(packet_loaded_avi || packet_is_avi_offer));
  assign packet_cancel_assembler = packet_cancel && !packet_island_committed;
  assign packet_cancel_link_assembler = packet_cancel_link && !packet_island_committed;

  hdmi_line_slot_scheduler #(.VIDEO_LOOKAHEAD_CYCLES(10), .H_COUNT_WIDTH(32)) slot_scheduler (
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
    .symbol_mode(symbol_mode), .symbol_payload_active(symbol_payload_active), .packet_start(packet_start)
  );


  function automatic logic [47:0] pcm_sample(input integer id);
    return {24'(~id), 24'(id)};
  endfunction

  // 在非采样边沿更新驱动。TVALID 和 TDATA 保持到实际握手。
  task automatic send_sample;
    @(negedge audio_pcm_clk);
    pcm = pcm_sample(accepted_count + 1);
    pcm_valid = 1'b1;
    do @(posedge audio_pcm_clk); while (audio_pcm_tready !== 1'b1);
    @(negedge audio_pcm_clk);
    pcm_valid = 1'b0;
  endtask

  always @(posedge audio_pcm_clk) begin
    if (resetn && pcm_valid) begin
      if (audio_pcm_tready === 1'b1) begin
        accepted_count = accepted_count + 1;
        accept_time[accepted_count] = $realtime;
      end else if (audio_pcm_tready === 1'b0 && fifo_full === 1'b1) begin
        full_stall_cycles = full_stall_cycles + 1;
      end
    end
    if (resetn && audio_overflow_event !== 1'b0)
      $fatal(1, "AXI-Stream backpressure raised an overflow event");
  end

  always @(posedge pixel_clk) begin : check_output
    integer slot_index;
    logic [19:0] observed_n, observed_cts;
    if (resetn) begin
      if (audio_underflow_event) begin
        if (fifo_empty !== 1'b1 || transmitted_count != accepted_count)
          $fatal(1, "Underflow without a drained FIFO and sample stream");
        underflow_count = underflow_count + 1;
      end
      if (packet_active && symbol_payload_active && packet_assembler.pixel_index == 0) begin
        case (packet_assembler.active_header[7:0])
          8'h01: begin
            for (slot_index = 0; slot_index < 4; slot_index = slot_index + 1) begin
              observed_n = {packet_assembler.active_sub[slot_index][39:36],
                            packet_assembler.active_sub[slot_index][47:40],
                            packet_assembler.active_sub[slot_index][55:48]};
              observed_cts = {packet_assembler.active_sub[slot_index][11:8],
                              packet_assembler.active_sub[slot_index][23:16],
                              packet_assembler.active_sub[slot_index][31:24]};
              if (observed_n !== 20'(ACR_N) || observed_cts !== 20'(EXPECTED_CTS))
                $fatal(1, "ACR subpacket %0d: N=%0d CTS=%0d", slot_index, observed_n, observed_cts);
            end
            acr_count = acr_count + 1;
          end
          8'h02: begin
            if (packet_assembler.active_header[11:8] === 4'd0)
              $fatal(1, "Audio sample packet has no present samples");
            for (slot_index = 0; slot_index < 4; slot_index = slot_index + 1) begin
              if (packet_assembler.active_header[8 + slot_index]) begin
                transmitted_count = transmitted_count + 1;
                if (transmitted_count > accepted_count ||
                    packet_assembler.active_sub[slot_index][47:0] !== pcm_sample(transmitted_count))
                  $fatal(1, "PCM sequence mismatch at sample %0d: got %012h, accepted=%0d",
                         transmitted_count, packet_assembler.active_sub[slot_index][47:0], accepted_count);
                sample_tx_time[transmitted_count] = $realtime;
              end
            end
          end
        endcase
      end
    end
  end

  task automatic drive_pcm(input integer count, input integer ppm);
    realtime period_ns, target_ns;
    period_ns = 1.0e9 / (AUDIO_RATE * (1.0 + ppm / 1.0e6));
    target_ns = $realtime;
    for (integer i = 0; i < count; i = i + 1) begin
      target_ns = target_ns + period_ns;
      if ($realtime < target_ns) #(target_ns - $realtime);
      send_sample();
    end
  endtask

  task automatic check_drift(input integer ppm);
    integer first_id, last_id, acr_start, underflow_start, stall_start;
    real input_ppm, output_ppm, expected_rate, duration_error_ns;
    first_id = accepted_count + 1;
    last_id = first_id + DRIFT_SAMPLES - 1;
    acr_start = acr_count;
    underflow_start = underflow_count;
    stall_start = full_stall_cycles;
    drive_pcm(DRIFT_SAMPLES, ppm);
    wait (transmitted_count == last_id);
    @(negedge pixel_clk);

    input_ppm = ((1.0e9 * (DRIFT_SAMPLES - 1) /
                 (accept_time[last_id] - accept_time[first_id])) / AUDIO_RATE - 1.0) * 1.0e6;
    if (input_ppm < ppm - 5.0 || input_ppm > ppm + 5.0)
      $fatal(1, "PCM stimulus drift error: target=%0d measured=%.2f ppm", ppm, input_ppm);
    output_ppm = ((1.0e9 * (DRIFT_SAMPLES - 1) /
                  (sample_tx_time[last_id] - sample_tx_time[first_id])) / AUDIO_RATE - 1.0) * 1.0e6;
    expected_rate = AUDIO_RATE * (1.0 + ppm / 1.0e6);
    duration_error_ns = (sample_tx_time[last_id] - sample_tx_time[first_id]) -
                        (1.0e9 * (DRIFT_SAMPLES - 1) / expected_rate);
    // 输出包位于离散行时隙，端点跨度应与输入相差最多两行。
    if (duration_error_ns < -2.0e9 * H_TOTAL / PCLK ||
        duration_error_ns >  2.0e9 * H_TOTAL / PCLK ||
        accepted_count != last_id || acr_count - acr_start < 30 ||
        underflow_count != underflow_start || full_stall_cycles != stall_start)
      $fatal(1, "Drift case %0d ppm: transmitted=%0d ACR=%0d underflow=%0d full stalls=%0d duration error=%.2f ns",
             ppm, transmitted_count - first_id + 1, acr_count - acr_start,
             underflow_count - underflow_start, full_stall_cycles - stall_start, duration_error_ns);
    $display("CTS_AUDIO_DRIFT: target_ppm=%0d input_ppm=%.2f output_ppm=%.2f samples=%0d ACR=%0d",
             ppm, input_ppm, output_ppm, DRIFT_SAMPLES, acr_count - acr_start);
  endtask

  initial begin : scenarios
    integer recovery_start, stalled_before, underflows_after_starvation;
    repeat (20) @(negedge pixel_clk);
    resetn = 1'b1;
    wait (hdmi_mode_active === 1'b1);
    repeat (8) @(negedge pixel_clk);
    hdmi_audio_enable = 1'b1;
    wait (audio_source.g_hdmi_audio_enabled.audio_run_enable === 1'b1);

    check_drift(-500);
    check_drift(500);
    check_drift(1000);

    // 保持音频模式，停止供样，等待真实 FIFO 空和下溢脉冲。
    wait (underflow_count > 0);
    @(negedge pixel_clk);
    recovery_start = transmitted_count;
    drive_pcm(8, 0);
    wait (transmitted_count == recovery_start + 8);
    @(negedge pixel_clk);
    underflows_after_starvation = underflow_count;
    if (transmitted_count != accepted_count)
      $fatal(1, "Pending samples after underflow recovery");

    // 以音频时钟进行合法的连续突发，直至 FIFO 满。等待每个样本握手并发包。
    stalled_before = full_stall_cycles;
    recovery_start = transmitted_count;
    repeat (48) send_sample();
    wait (transmitted_count == recovery_start + 48);
    @(negedge pixel_clk);
    if (full_stall_cycles == stalled_before || transmitted_count != accepted_count ||
        underflow_count != underflows_after_starvation || fifo_full !== 1'b0)
      $fatal(1, "FIFO full recovery failed: stalls=%0d pending=%0d underflows=%0d full=%b",
             full_stall_cycles - stalled_before, accepted_count - transmitted_count,
             underflow_count - underflows_after_starvation, fifo_full);
    $display("TEST_PASS: async PCM drift, FIFO underflow and full recovery, samples=%0d ACR=%0d underflow=%0d full_stall_cycles=%0d",
             transmitted_count, acr_count, underflow_count, full_stall_cycles);
    $finish;
  end

  initial begin
    #180ms;
    $fatal(1, "Audio test timed out: accepted=%0d transmitted=%0d ACR=%0d underflows=%0d full stalls=%0d",
           accepted_count, transmitted_count, acr_count, underflow_count, full_stall_cycles);
  end
endmodule
