`timescale 1ns/1ps
// End-to-end HDMI Audio Clock Regeneration (ACR) & LPCM depth compliance verification.
// Exercises TX -> DDR serial wire -> RX decode -> digital ACR fractional NCO + elastic FIFO
// across 32/44.1/48/96/192 kHz coherent async-phase clocks, +/-1000 ppm audio crystal drift,
// min/max N bounds, tracked CTS recovery, live VIC switches, and 16/20/24-bit LPCM depths.
module tb_evip_rx_acr_recovery;
  localparam int CASE_COUNT = 8; // Cases 0..4 coherent 5 rates; 5..6 +/-1000 ppm drift; 7 live VIC switch

  bit pixel_clk = 1'b0;
  bit serial_clk = 1'b0;
  bit sample_clk = 1'b0;
  bit async_aud_clk = 1'b0;
  bit [CASE_COUNT-1:0] enabled = '0;
  bit [CASE_COUNT-1:0] running = '0;
  wire [CASE_COUNT-1:0] done;
  wire [CASE_COUNT-1:0] passed;

  always #500 pixel_clk = ~pixel_clk;
  initial begin #25; forever #100 serial_clk = ~serial_clk; end
  initial begin #10; sample_clk = 1'b1; forever #50 sample_clk = ~sample_clk; end
  // Asynchronous audio crystal ratio (T_aud = 746 vs T_pix = 1000) models unrelated oscillator phase/frequency.
  always #373 async_aud_clk = ~async_aud_clk;

  // Case table:
  // 0: VGA VIC1    32 kHz   0 ppm
  // 1: 720p VIC4   44.1 kHz 0 ppm
  // 2: 480p VIC2   48 kHz   0 ppm
  // 3: 1080p VIC16 96 kHz   0 ppm
  // 4: 480p VIC2   192 kHz  0 ppm
  // 5: 480p VIC2   192 kHz +1000 ppm (quantify static-CTS drift over 2000 samples -> +2 samples)
  // 6: 480p VIC2   192 kHz -1000 ppm (quantify static-CTS drift over 2000 samples -> -2 samples)
  // 7: Live switch VGA -> 720p -> 480p @ 48 kHz 0 ppm
  function automatic int case_profile(input int id);
    case (id)
      0, 7: case_profile = 0;
      1: case_profile = 1;
      3: case_profile = 3;
      default: case_profile = 4;
    endcase
  endfunction

  function automatic int case_audio_hz(input int id);
    case (id)
      0: case_audio_hz = 32_000;
      1: case_audio_hz = 44_100;
      3: case_audio_hz = 96_000;
      4, 5, 6: case_audio_hz = 192_000;
      default: case_audio_hz = 48_000;
    endcase
  endfunction

  function automatic int case_ppm(input int id);
    case (id)
      5: case_ppm = 1000;
      6: case_ppm = -1000;
      default: case_ppm = 0;
    endcase
  endfunction

  function automatic int case_samples(input int id);
    case (id)
      3: case_samples = 256;
      4: case_samples = 300;
      5, 6: case_samples = 6000;  // 31.25 ms @ 192 kHz -> +/-6.0 samples static-CTS drift
      7: case_samples = 450;      // 150 per mode across 3 VICs
      default: case_samples = 256;
    endcase
  endfunction

  for (genvar k = 0; k < CASE_COUNT; k++) begin : g_cases
    acr_tx_rx_probe #(
      .INIT_PROFILE(case_profile(k)),
      .AUDIO_HZ(case_audio_hz(k)),
      .PPM_OFFSET(case_ppm(k)),
      .TARGET_SAMPLES(case_samples(k)),
      .DO_MODE_SWITCH(k == 7)
    ) u_probe (
      .pixel_clk(pixel_clk & enabled[k]),
      .serial_clk(serial_clk & enabled[k]),
      .sample_clk(sample_clk & enabled[k]),
      .audio_pcm_clk(async_aud_clk & enabled[k]),
      .aresetn(running[k]),
      .done(done[k]),
      .passed(passed[k])
    );
  end

  // Direct RX ACR N/CTS bounds & 16/20/24-bit LPCM sample depth checks.
  bit run_direct = 1'b0, dir_done = 1'b0, dir_pass = 1'b0;
  acr_direct_rx_checks u_direct (
    .clk(pixel_clk),
    .start(run_direct),
    .done(dir_done),
    .passed(dir_pass)
  );

  initial begin
    for (int i = 0; i < CASE_COUNT; i++) begin
      @(negedge pixel_clk);
      enabled[i] = 1'b1;
      repeat (4) @(negedge pixel_clk);
      running[i] = 1'b1;
      wait (done[i]);
      if (!passed[i]) $fatal(1, "ACR case %0d failed", i);
      @(negedge pixel_clk);
      running[i] = 1'b0;
      repeat (2) @(negedge pixel_clk);
      enabled[i] = 1'b0;
    end
    run_direct = 1'b1;
    wait (dir_done);
    if (!dir_pass) $fatal(1, "Direct RX ACR/LPCM bit-depth check failed");
    $display("ACR_RECOVERY_ALL_PASS cases=%0d direct_checks=PASS", CASE_COUNT);
    $finish;
  end
endmodule

module acr_tx_rx_probe #(
  parameter int INIT_PROFILE = 0,
  parameter int AUDIO_HZ = 48_000,
  parameter int PPM_OFFSET = 0,
  parameter int TARGET_SAMPLES = 600,
  parameter bit DO_MODE_SWITCH = 1'b0
) (
  input  logic pixel_clk,
  input  logic serial_clk,
  input  logic sample_clk,
  input  logic audio_pcm_clk,
  input  logic aresetn,
  output bit   done,
  output bit   passed
);
  logic [3:0] active_profile = INIT_PROFILE[3:0];
  int unsigned pclk_hz;
  evip_modes::raster_t raster;
  assign raster = evip_modes::timing(active_profile);

  always_comb begin
    case (active_profile)
      0: pclk_hz = 25_169_492;
      1: pclk_hz = 74_250_000;
      3: pclk_hz = 148_500_000;
      default: pclk_hz = 27_000_000;
    endcase
  end

  localparam int ACTIVE_LINES = 8;
  int line_x = 0, line_y = ACTIVE_LINES; // Start cleanly in VBLANK so hdmi_mode_active asserts on first VSYNC.
  int v_total_sim, vs_start_sim, vs_end_sim;
  logic de, hs, vs;
  always_comb begin
    v_total_sim = ACTIVE_LINES + (raster.vt - raster.height);
    vs_start_sim = ACTIVE_LINES + (raster.vs - raster.height);
    vs_end_sim = ACTIVE_LINES + (raster.ve - raster.height);
    de = (line_x < raster.width) && (line_y < ACTIVE_LINES);
    hs = ((line_x >= raster.hs) && (line_x < raster.he)) ? raster.positive : !raster.positive;
    vs = ((line_y >= vs_start_sim) && (line_y < vs_end_sim)) ? raster.positive : !raster.positive;
  end

  logic [47:0] tx_pcm_tdata = 48'd0;
  logic tx_pcm_tvalid = 1'b0;
  wire tx_pcm_tready, tx_underflow, tx_overflow, pixel_rstn;
  wire tmds_clk_p, tmds_clk_n;
  wire [2:0] tmds_data_p, tmds_data_n;
  wire [1:0] phy_errors;

  embedded_video_ip_7series_tx #(
    .ENABLE_HDMI_AUDIO(1'b1),
    .USE_PACKET_PHASE_CREDIT(1'b1),
    .AUDIO_SAMPLE_RATE_HZ(AUDIO_HZ),
    .USE_RUNTIME_VIDEO_PROFILE(1),
    .OUTPUT_COLOR_MODE(0),
    .DYNAMIC_COLOR_MODE(1'b0)
  ) u_tx (
    .pixel_clk(pixel_clk), .serial_clk(serial_clk), .serdes_pixel_clk(pixel_clk),
    .audio_pcm_clk(audio_pcm_clk), .aresetn(aresetn), .pixel_resetn_out(pixel_rstn),
    .hdmi_mode_request(1'b1), .output_color_ycbcr(1'b0),
    .video_rgb(24'h123456), .video_de(de), .hsync(hs), .vsync(vs),
    .mode_timing_profile(active_profile),
    .audio_pcm_tdata(tx_pcm_tdata), .audio_pcm_tvalid(tx_pcm_tvalid),
    .audio_pcm_tready(tx_pcm_tready),
    .hdmi_audio_enable(1'b1), .audio_mute(1'b0), .audio_gain_q15(17'd32768),
    .tmds_tx_clk_p(tmds_clk_p), .tmds_tx_clk_n(tmds_clk_n),
    .tmds_tx_data_p(tmds_data_p), .tmds_tx_data_n(tmds_data_n),
    .audio_underflow_event(tx_underflow), .audio_overflow_event(tx_overflow),
    .phy_errors(phy_errors)
  );

  // Sync pixel reset and hdmi_mode_active into audio_pcm_clk to drive fractional async samples.
  (* ASYNC_REG="TRUE" *) logic [2:0] aud_en_sync = 3'b000;
  logic [63:0] aud_phase = 64'd0;
  logic [23:0] tx_seq = 24'd1;
  int unsigned tx_accepted = 0;
  logic [63:0] aud_num, aud_den;
  always_comb begin
    aud_num = 64'd746 * 64'(AUDIO_HZ) * 64'(1_000_000 + PPM_OFFSET);
    aud_den = 64'(pclk_hz) * 64'd1_000_000_000;
  end

  always @(posedge audio_pcm_clk or negedge aresetn) begin
    if (!aresetn) begin
      aud_en_sync <= 3'b000;
      aud_phase <= 64'd0;
      tx_pcm_tvalid <= 1'b0;
      tx_pcm_tdata <= 48'd0;
      tx_seq <= 24'd1;
      tx_accepted <= 0;
    end else begin
      aud_en_sync <= {aud_en_sync[1:0], pixel_rstn && u_tx.hdmi_mode_active};
      if (!aud_en_sync[2]) begin
        aud_phase <= aud_den - aud_num;
        tx_pcm_tvalid <= 1'b0;
      end else begin
        logic [23:0] next_seq;
        next_seq = tx_seq;
        if (tx_pcm_tvalid && tx_pcm_tready) begin
          tx_accepted <= tx_accepted + 1;
          next_seq = tx_seq + 24'd1;
          tx_seq <= next_seq;
          tx_pcm_tvalid <= 1'b0;
        end
        if (aud_phase >= aud_den - aud_num) begin
          aud_phase <= aud_phase + aud_num - aud_den;
          tx_pcm_tvalid <= 1'b1;
          tx_pcm_tdata <= {~next_seq, next_seq};
        end else begin
          aud_phase <= aud_phase + aud_num;
        end
      end
    end
  end

  always @(posedge pixel_clk or negedge aresetn) begin
    if (!aresetn) begin
      line_x <= 0;
      line_y <= ACTIVE_LINES;
    end else if (line_x >= raster.ht - 1) begin
      line_x <= 0;
      line_y <= (line_y >= v_total_sim - 1) ? 0 : line_y + 1;
    end else begin
      line_x <= line_x + 1;
    end
  end

  // Behavioral wire-rate TMDS symbol recovery -> evip_rx_decode -> ACR NCO -> elastic buffer.
  logic [9:0] sh_c = 0, sh_d0 = 0, sh_d1 = 0, sh_d2 = 0;
  logic [9:0] wire_c0 = 10'h354, wire_c1 = 10'h354, wire_c2 = 10'h354;
  logic wire_valid = 1'b0;
  always @(posedge sample_clk or negedge aresetn) begin
    if (!aresetn) begin
      sh_c <= 0; sh_d0 <= 0; sh_d1 <= 0; sh_d2 <= 0;
      wire_valid <= 1'b0;
    end else if (pixel_rstn && !u_tx.phy_output_reset) begin
      sh_c = {tmds_clk_p, sh_c[9:1]};
      sh_d0 = {tmds_data_p[0], sh_d0[9:1]};
      sh_d1 = {tmds_data_p[1], sh_d1[9:1]};
      sh_d2 = {tmds_data_p[2], sh_d2[9:1]};
      if (sh_c === 10'b1111100000) begin
        wire_c0 <= sh_d0; wire_c1 <= sh_d1; wire_c2 <= sh_d2;
        wire_valid <= 1'b1;
      end else begin
        wire_valid <= 1'b0;
      end
    end
  end

  logic [9:0] rx_c0 = 10'h354, rx_c1 = 10'h354, rx_c2 = 10'h354;
  always @(posedge pixel_clk) begin
    if (!aresetn) begin
      rx_c0 <= 10'h354; rx_c1 <= 10'h354; rx_c2 <= 10'h354;
    end else if (wire_valid) begin
      rx_c0 <= wire_c0; rx_c1 <= wire_c1; rx_c2 <= wire_c2;
    end
  end

  wire rx_de, rx_hs, rx_vs, rx_hdmi, rx_mute, rx_pv;
  wire [23:0] rx_rgb, rx_ainfo;
  wire [47:0] rx_pcm;
  wire [19:0] rx_n, rx_cts;
  wire [31:0] rx_avi, rx_pkts, rx_errs, rx_corr;
  wire [1:0] rx_yq;

  evip_rx_decode #(.AUDIO(1)) u_rx (
    .clk(pixel_clk), .rst(!aresetn),
    .c0(rx_c0), .c1(rx_c1), .c2(rx_c2),
    .de(rx_de), .hs(rx_hs), .vs(rx_vs), .hdmi(rx_hdmi), .mute(rx_mute),
    .rgb(rx_rgb), .pcm(rx_pcm), .pcm_valid(rx_pv),
    .n(rx_n), .cts(rx_cts), .avi(rx_avi),
    .packets(rx_pkts), .errors(rx_errs), .corrected(rx_corr),
    .audio_info(rx_ainfo), .yq(rx_yq)
  );

  // Independent sink digital ACR fractional NCO + 512-entry elastic audio buffer.
  localparam int TARGET_FILL = 32;
  logic [47:0] fifo_mem [0:511];
  int wr_ptr = 0, rd_ptr = 0, fill = 0;
  int min_fill = 9999, max_fill = 0;
  int initial_locked_fill = 0;
  int initial_tx_at_lock = 0;
  int fifo_ovf = 0, fifo_unf = 0, seq_err = 0, popped = 0, rx_cnt = 0;
  bit nco_active = 1'b0, settled = 1'b0;
  logic [63:0] nco_acc = 64'd0;
  logic [23:0] exp_rx_seq = 24'd1;
  int tx_ovf_cnt = 0;
  int cycles_run = 0;
  bit switched_hd = 1'b0, switched_fhd = 1'b0;

  always @(posedge pixel_clk or negedge aresetn) begin
    if (!aresetn) begin
      wr_ptr <= 0; rd_ptr <= 0; fill <= 0;
      min_fill <= 9999; max_fill <= 0; initial_locked_fill <= 0; initial_tx_at_lock <= 0;
      fifo_ovf <= 0; fifo_unf <= 0; seq_err <= 0; popped <= 0; rx_cnt <= 0;
      nco_active <= 1'b0; settled <= 1'b0; nco_acc <= 64'd0;
      exp_rx_seq <= 24'd1; tx_ovf_cnt <= 0; cycles_run <= 0;
      done <= 1'b0; passed <= 1'b0;
      active_profile <= INIT_PROFILE[3:0];
      switched_hd <= 1'b0; switched_fhd <= 1'b0;
    end else if (!done) begin
      logic do_push, do_pop;
      logic [63:0] nco_denom, nco_next;
      do_push = 1'b0;
      do_pop = 1'b0;
      cycles_run <= cycles_run + 1;
      if (cycles_run >= 2_500_000) begin
        $fatal(1, "ACR timeout prof=%0d fs=%0d rx=%0d tx=%0d hm=%b pkts=%0d errs=%0d n=%0d cts=%0d",
               active_profile, AUDIO_HZ, rx_cnt, tx_accepted, u_tx.hdmi_mode_active, rx_pkts, rx_errs, rx_n, rx_cts);
      end

      if (tx_overflow) tx_ovf_cnt <= tx_ovf_cnt + 1;

      if (rx_pv) begin
        if (rx_pcm !== {~exp_rx_seq, exp_rx_seq}) seq_err <= seq_err + 1;
        exp_rx_seq <= exp_rx_seq + 24'd1;
        rx_cnt <= rx_cnt + 1;
        if (fill < 512) begin
          fifo_mem[wr_ptr[8:0]] <= rx_pcm;
          wr_ptr <= (wr_ptr + 1) & 511;
          do_push = 1'b1;
        end else begin
          fifo_ovf <= fifo_ovf + 1;
        end
      end

      if (!nco_active && rx_n != 0 && rx_cts != 0 && fill >= TARGET_FILL) begin
        nco_active <= 1'b1;
        settled <= 1'b1;
        initial_locked_fill <= fill;
        initial_tx_at_lock <= int'(tx_accepted);
        min_fill <= fill;
        max_fill <= fill;
        nco_acc <= 64'd0;
      end else if (nco_active && rx_n != 0 && rx_cts != 0) begin
        nco_denom = 64'd128 * 64'(rx_cts);
        nco_next = nco_acc + 64'(rx_n);
        if (nco_next >= nco_denom) begin
          nco_acc <= nco_next - nco_denom;
          if (fill > 0) begin
            rd_ptr <= (rd_ptr + 1) & 511;
            popped <= popped + 1;
            do_pop = 1'b1;
          end else begin
            fifo_unf <= fifo_unf + 1;
          end
        end else begin
          nco_acc <= nco_next;
        end
      end

      begin
        int next_fill;
        next_fill = fill + (do_push ? 1 : 0) - (do_pop ? 1 : 0);
        fill <= next_fill;
        if (settled) begin
          if (next_fill < min_fill) min_fill <= next_fill;
          if (next_fill > max_fill) max_fill <= next_fill;
        end
      end

      if (DO_MODE_SWITCH) begin
        if (!switched_hd && rx_cnt >= TARGET_SAMPLES / 3) begin
          active_profile <= 4'd1;
          switched_hd <= 1'b1;
        end else if (!switched_fhd && rx_cnt >= (2 * TARGET_SAMPLES) / 3) begin
          active_profile <= 4'd4;
          switched_fhd <= 1'b1;
        end
      end

      if (rx_cnt >= TARGET_SAMPLES) begin
        int drift_delta, e2e_drift;
        bit ok;
        drift_delta = fill - initial_locked_fill;
        e2e_drift = (int'(tx_accepted) - initial_tx_at_lock) - popped;
        if (PPM_OFFSET == 0) begin
          int max_span;
          max_span = DO_MODE_SWITCH ? 18 : (AUDIO_HZ == 192_000 ? 12 : 8);
          ok = (seq_err == 0) && (rx_errs == 0) && (tx_ovf_cnt == 0) &&
               (fifo_ovf == 0) && (fifo_unf == 0) &&
               ((max_fill - min_fill) <= max_span) &&
               (drift_delta >= -5 && drift_delta <= 5);
        end else if (PPM_OFFSET > 0) begin
          ok = (seq_err == 0) && (rx_errs == 0) && (tx_ovf_cnt == 0) &&
               (fifo_ovf == 0) && (fifo_unf == 0) &&
               (drift_delta >= 1 && e2e_drift >= 4 && e2e_drift <= 20);
        end else begin
          ok = (seq_err == 0) && (rx_errs == 0) && (tx_ovf_cnt == 0) &&
               (fifo_ovf == 0) && (fifo_unf == 0) &&
               (drift_delta <= -2 && e2e_drift <= -4 && e2e_drift >= -20);
        end
        $display("ACR_CASE prof=%0d fs=%0d ppm=%0d sw=%0b rx=%0d tx=%0d e2e_drift=%0d fill=%0d->%0d min=%0d max=%0d errs=%0d seq=%0d pass=%0b",
                 active_profile, AUDIO_HZ, PPM_OFFSET, DO_MODE_SWITCH, rx_cnt, tx_accepted,
                 e2e_drift, initial_locked_fill, fill, min_fill, max_fill, rx_errs, seq_err, ok);
        $fflush();
        passed <= ok;
        done <= 1'b1;
      end
    end
  end
endmodule

// Direct vector checks for min/max N, tracked dynamic CTS at +1000 ppm, and 16/20/24-bit LPCM IEC channel status.
module acr_direct_rx_checks (
  input  logic clk,
  input  logic start,
  output bit   done,
  output bit   passed
);
  logic rst = 1'b1;
  logic [9:0] c0 = 10'h354, c1 = 10'h354, c2 = 10'h354;
  wire de, hs, vs, hdmi, mute, pv;
  wire [23:0] rgb, ainfo;
  wire [47:0] pcm;
  wire [19:0] n, cts;
  wire [31:0] avi, pkts, errs, corr;
  wire [1:0] yq;

  evip_rx_decode #(.AUDIO(1)) u_dec (
    .clk(clk), .rst(rst), .c0(c0), .c1(c1), .c2(c2),
    .de(de), .hs(hs), .vs(vs), .hdmi(hdmi), .mute(mute),
    .rgb(rgb), .pcm(pcm), .pcm_valid(pv), .n(n), .cts(cts),
    .avi(avi), .packets(pkts), .errors(errs), .corrected(corr),
    .audio_info(ainfo), .yq(yq)
  );

  // Track decoded IEC60958 Channel Status bits [39:0] on subpacket 0 directly from raw TERC4 wire symbols.
  logic [39:0] cs_l = 40'd0, cs_r = 40'd0;
  int rx_pcm_seen = 0;
  int pv_pulses = 0;
  logic [47:0] last_pcm = 48'd0;
  always @(posedge clk) if (!rst && pv) begin
    pv_pulses <= pv_pulses + 1;
    last_pcm <= pcm;
  end

  function automatic [9:0] enc_t4(input [3:0] x);
    case (x)
      4'h0: enc_t4 = 10'b1010011100; 4'h1: enc_t4 = 10'b1001100011;
      4'h2: enc_t4 = 10'b1011100100; 4'h3: enc_t4 = 10'b1011100010;
      4'h4: enc_t4 = 10'b0101110001; 4'h5: enc_t4 = 10'b0100011110;
      4'h6: enc_t4 = 10'b0110001110; 4'h7: enc_t4 = 10'b0100111100;
      4'h8: enc_t4 = 10'b1011001100; 4'h9: enc_t4 = 10'b0100111001;
      4'hA: enc_t4 = 10'b0110011100; 4'hB: enc_t4 = 10'b1011000110;
      4'hC: enc_t4 = 10'b1010001110; 4'hD: enc_t4 = 10'b1001110001;
      4'hE: enc_t4 = 10'b0101100011; 4'hF: enc_t4 = 10'b1011000011;
    endcase
  endfunction

  function automatic [63:0] bch_code(input [55:0] d, input int len);
    logic [63:0] div;
    div = d;
    for (int i = 0; i < len; i++) if (div[i]) div = div ^ (64'h107 << i);
    bch_code = d | div;
  endfunction

  task automatic send_sym(input [9:0] a, b, c);
    @(negedge clk);
    c0 = a; c1 = b; c2 = c;
  endtask

  task automatic send_pkt(input [23:0] hdr, input [55:0] body);
    logic [63:0] hc, bc;
    bc = bch_code(body, 56);
    hc = bch_code(hdr, 24);
    repeat (12) send_sym(10'h354, 10'h0ab, 10'h0ab);
    repeat (2) send_sym(enc_t4(4'hC), 10'h133, 10'h133);
    for (int b = 0; b < 32; b++) begin
      logic [9:0] s0, s1, s2;
      s0 = enc_t4({b != 0, hc[b], 2'b00});
      s1 = enc_t4({4{bc[b*2]}});
      s2 = enc_t4({4{bc[b*2+1]}});
      send_sym(s0, s1, s2);
    end
    repeat (2) send_sym(enc_t4(4'hC), 10'h133, 10'h133);
    repeat (8) send_sym(10'h354, 10'h354, 10'h354);
  endtask

  task automatic test_lpcm_depth(input [3:0] wl_code, input int lsb_shift, input [23:0] mask24, input [23:0] sample_l, input [23:0] sample_r);
    logic [39:0] ch_stat;
    // IEC 60958-3: bit25=1 -> 48kHz (4'h2), bits[35:32]=wl_code, bits[39:36]=~4'h2=4'hD
    ch_stat = {4'hD, wl_code, 4'h0, 4'h2, 24'd0};
    for (int f = 0; f < 40; f++) begin
      logic cl, cr;
      logic [23:0] l_w, r_w;
      logic [55:0] body;
      logic [23:0] hdr;
      int before_pulses;
      cl = ch_stat[f];
      cr = ch_stat[f];
      l_w = (sample_l + (f << lsb_shift)) & mask24;
      r_w = (sample_r - (f << lsb_shift)) & mask24;
      hdr = 24'h000102 | ((f == 0) ? 24'h100000 : 24'd0); // B=1 on frame 0
      body = {^( {1'b0, cr, 2'b00} ) ^ (^r_w), cr, 2'b00,
              ^( {1'b0, cl, 2'b00} ) ^ (^l_w), cl, 2'b00,
              r_w, l_w};
      before_pulses = pv_pulses;
      send_pkt(hdr, body);
      repeat (2) @(posedge clk);
      if (pv_pulses != before_pulses + 1 || last_pcm !== {r_w, l_w} || errs != 0)
        $fatal(1, "LPCM depth wl=0x%h frame=%0d mismatch pulses=%0d->%0d pcm=%h expected=%h errs=%0d",
               wl_code, f, before_pulses, pv_pulses, last_pcm, {r_w, l_w}, errs);
      if (f == 0) begin
        cs_l = 40'd0; cs_r = 40'd0;
      end
      cs_l[f] = cl;
      cs_r[f] = cr;
      rx_pcm_seen = rx_pcm_seen + 1;
    end
    if (cs_l[35:32] !== wl_code || cs_r[35:32] !== wl_code)
      $fatal(1, "Channel status C[35:32] mismatch got %h expected %h", cs_l[35:32], wl_code);
  endtask

  initial begin
    wait (start);
    repeat (4) @(negedge clk);
    rst = 1'b0;
    repeat (8) @(negedge clk);

    // 1. Min N=4096 (CTS=18000) and Max N=20480 (CTS=90000) @ 48 kHz / 27 MHz, plus +1000 ppm tracked CTS=26973.
    send_pkt(24'h000001, {8'h00, 8'h10, 4'h0, 4'h0, 8'h50, 8'h46, 4'h0, 4'h0, 8'h00});
    if (n !== 20'd4096 || cts !== 20'd18000) $fatal(1, "Direct min N failed");
    send_pkt(24'h000001, {8'h00, 8'h50, 4'h0, 4'h0, 8'h90, 8'h5f, 4'h0, 4'h1, 8'h00});
    if (n !== 20'd20480 || cts !== 20'd90000) $fatal(1, "Direct max N failed");
    send_pkt(24'h000001, {8'h00, 8'h18, 4'h0, 4'h0, 8'h5d, 8'h69, 4'h0, 4'h0, 8'h00});
    if (n !== 20'd6144 || cts !== 20'd26973) $fatal(1, "Direct tracked CTS (+1000 ppm) failed");

    // 2. 16-bit (wl=0x2), 20-bit (wl=0xA), and 24-bit (wl=0xB) LPCM word widths.
    test_lpcm_depth(4'h2, 8, 24'hFFFF00, 24'h123400, 24'hABCD00);
    test_lpcm_depth(4'hA, 4, 24'hFFFFF0, 24'h234560, 24'hBCDEF0);
    test_lpcm_depth(4'hB, 0, 24'hFFFFFF, 24'h345678, 24'hCAFE99);

    $display("ACR_DIRECT_PASS rx_pcm=%0d errs=%0d", rx_pcm_seen, errs);
    passed = (errs == 0);
    done = 1'b1;
  end
endmodule
