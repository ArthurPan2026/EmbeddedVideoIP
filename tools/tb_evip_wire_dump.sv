`timescale 1ns/1ps
// Standalone serial wire dumper for embedded_video_ip_7series_tx.
// Captures the actual differential DDR TMDS pins (tmds_tx_clk_p/n and tmds_tx_data_p/n),
// locks character boundaries solely from the serialized 10'b1111100000 TMDS clock pattern,
// and writes raw 10-bit (ch0 ch1 ch2) hex symbols for independent Python HDMI 1.4b analysis.
module tb_evip_wire_dump;
  parameter integer MODE_PROFILE = 0;       // 0=640x480p60, 1=720p60, 3=1080p60, 4=720x480p60
  parameter bit     HDMI_MODE = 1'b1;
  parameter bit     YCBCR_MODE = 1'b0;
  parameter integer YCC_RANGE = 0;          // 0=Limited, 1=Full
  parameter integer AUDIO_HZ = 48_000;
  parameter integer DUMP_SYMBOLS = 200_000; // Number of 10-bit serial symbol triples to dump

  evip_modes::raster_t raster;
  initial raster = evip_modes::timing(MODE_PROFILE[3:0]);

  function automatic integer profile_pclk_hz(input integer prof);
    case (prof)
      0: profile_pclk_hz = 25_169_492;
      1: profile_pclk_hz = 74_250_000;
      2: profile_pclk_hz = 74_250_000;
      3: profile_pclk_hz = 148_500_000;
      4, 5: profile_pclk_hz = 27_000_000;
      6, 7: profile_pclk_hz = 27_000_000;
      8: profile_pclk_hz = 74_250_000;
      default: profile_pclk_hz = 25_169_492;
    endcase
  endfunction

  localparam integer PCLK_HZ = profile_pclk_hz(MODE_PROFILE);
  localparam integer VBLANK_LINES = 8; // Compact frame height above VBLANK keeps full active + VSYNC + ECP coverage fast.

  logic pixel_clk = 1'b0;
  logic serial_clk = 1'b0;
  logic sample_clk = 1'b0;
  logic aresetn = 1'b0;

  always #500 pixel_clk = ~pixel_clk;
  initial begin
    #25;
    forever #100 serial_clk = ~serial_clk;
  end
  // Behavioral output serdes launches bit 0 on posedge pixel_clk and bits 1..9 on DDR serial_clk edges;
  // sample at 10 ns after posedge pixel_clk and every 100 ns thereafter so each UI is sampled once.
  initial begin
    #10;
    sample_clk = 1'b1;
    forever #50 sample_clk = ~sample_clk;
  end

  integer x = 0;
  integer y = 0;
  logic [23:0] video_rbg = 24'd0;
  logic video_de = 1'b0;
  logic hsync = 1'b1;
  logic vsync = 1'b1;
  logic [47:0] audio_pcm_tdata = 48'd0;
  logic audio_pcm_tvalid = 1'b0;
  wire audio_pcm_tready;
  wire pixel_resetn_out;
  wire tmds_tx_clk_p, tmds_tx_clk_n;
  wire [2:0] tmds_tx_data_p, tmds_tx_data_n;
  wire audio_underflow_event, audio_overflow_event;
  wire [1:0] phy_errors;

  // Generate an exact HDMI raster with a compact active block before full VBLANK
  // so VSYNC, ECP control runs, AVI/Audio InfoFrames, ACR, and >=192 audio frames fit fast.
  localparam integer ACTIVE_TEST_LINES = 16;
  integer v_total_sim = 0;
  integer vs_start_sim = 0;
  integer vs_end_sim = 0;

  always @(*) begin
    video_de = (x < raster.width) && (y < ACTIVE_TEST_LINES);
    hsync = ((x >= raster.hs) && (x < raster.he)) ? raster.positive : !raster.positive;
    vsync = ((y >= vs_start_sim) && (y < vs_end_sim)) ? raster.positive : !raster.positive;

    // Distinct stripes in TX RBG port order {R, B, G}: Black, White, Red, Green, Blue, gradient.
    if (!video_de) begin
      video_rbg = 24'd0;
    end else if (x < 32) begin
      video_rbg = 24'h000000;
    end else if (x < 64) begin
      video_rbg = 24'hFFFFFF;
    end else if (x < 96) begin
      video_rbg = 24'hFF0000; // R=FF, B=00, G=00
    end else if (x < 128) begin
      video_rbg = 24'h0000FF; // R=00, B=00, G=FF
    end else if (x < 160) begin
      video_rbg = 24'h00FF00; // R=00, B=FF, G=00
    end else begin
      video_rbg = {x[7:0], y[7:0], 8'(x + y)};
    end
  end

  integer audio_phase = 0;
  logic [23:0] cur_sample = 24'd1;

  always @(posedge pixel_clk or negedge aresetn) begin
    if (!aresetn) begin
      x <= 0;
      y <= 0;
      audio_phase <= PCLK_HZ - AUDIO_HZ;
      audio_pcm_tvalid <= 1'b0;
      audio_pcm_tdata <= 48'd0;
      cur_sample <= 24'd1;
    end else begin
      if (x == raster.ht - 1) begin
        x <= 0;
        y <= (y == v_total_sim - 1) ? 0 : y + 1;
      end else begin
        x <= x + 1;
      end

      if (HDMI_MODE && dut.hdmi_mode_active) begin
        if (audio_phase + AUDIO_HZ >= PCLK_HZ) begin
          audio_phase <= audio_phase + AUDIO_HZ - PCLK_HZ;
          audio_pcm_tvalid <= 1'b1;
          audio_pcm_tdata <= {~cur_sample, cur_sample};
        end else begin
          audio_phase <= audio_phase + AUDIO_HZ;
          if (audio_pcm_tvalid && audio_pcm_tready) begin
            cur_sample <= cur_sample + 24'd1;
            audio_pcm_tvalid <= 1'b0;
          end
        end
      end else begin
        audio_phase <= PCLK_HZ - AUDIO_HZ;
        audio_pcm_tvalid <= 1'b0;
      end
    end
  end

  embedded_video_ip_7series_tx #(
    .ENABLE_HDMI_AUDIO(1'b1),
    .USE_PACKET_PHASE_CREDIT(1'b1),
    .AUDIO_SAMPLE_RATE_HZ(AUDIO_HZ),
    .USE_RUNTIME_VIDEO_PROFILE(1),
    .OUTPUT_COLOR_MODE(0),
    .DYNAMIC_COLOR_MODE(1'b1),
    .COLORIMETRY(1),
    .YCC_RANGE(YCC_RANGE)
  ) dut (
    .pixel_clk(pixel_clk),
    .serial_clk(serial_clk),
    .serdes_pixel_clk(pixel_clk),
    .audio_pcm_clk(pixel_clk),
    .aresetn(aresetn),
    .pixel_resetn_out(pixel_resetn_out),
    .hdmi_mode_request(HDMI_MODE),
    .output_color_ycbcr(YCBCR_MODE),
    .video_rgb(video_rbg),
    .video_de(video_de),
    .hsync(hsync),
    .vsync(vsync),
    .mode_timing_profile(MODE_PROFILE[3:0]),
    .audio_pcm_tdata(audio_pcm_tdata),
    .audio_pcm_tvalid(audio_pcm_tvalid),
    .audio_pcm_tready(audio_pcm_tready),
    .hdmi_audio_enable(HDMI_MODE),
    .audio_mute(1'b0),
    .audio_gain_q15(17'd32768),
    .tmds_tx_clk_p(tmds_tx_clk_p),
    .tmds_tx_clk_n(tmds_tx_clk_n),
    .tmds_tx_data_p(tmds_tx_data_p),
    .tmds_tx_data_n(tmds_tx_data_n),
    .audio_underflow_event(audio_underflow_event),
    .audio_overflow_event(audio_overflow_event),
    .phy_errors(phy_errors)
  );

  // Differential serial wire receiver locked purely by the 10'b1111100000 TMDS clock pattern.
  string out_path = "wire_dump.hex";
  integer dump_limit = DUMP_SYMBOLS;
  integer fd = 0;
  integer dumped = 0;
  integer clk_match_seen = 0;
  logic [9:0] shift_clk = 10'd0;
  logic [9:0] shift_d0 = 10'd0, shift_d1 = 10'd0, shift_d2 = 10'd0;

  initial begin
    raster = evip_modes::timing(MODE_PROFILE[3:0]);
    v_total_sim = ACTIVE_TEST_LINES + (raster.vt - raster.height);
    vs_start_sim = ACTIVE_TEST_LINES + (raster.vs - raster.height);
    vs_end_sim = ACTIVE_TEST_LINES + (raster.ve - raster.height);
    void'($value$plusargs("OUT=%s", out_path));
    void'($value$plusargs("DUMP_SYMBOLS=%d", dump_limit));
    fd = $fopen(out_path, "w");
    if (fd == 0) $fatal(1, "Failed to open dump output file: %s", out_path);
    repeat (8) @(posedge pixel_clk);
    aresetn = 1'b1;
  end

  always @(posedge sample_clk) begin
    if (aresetn && pixel_resetn_out && !dut.phy_output_reset) begin
      if (tmds_tx_clk_n !== ~tmds_tx_clk_p)
        $fatal(1, "TMDS clock differential polarity violation");
      if (tmds_tx_data_n !== ~tmds_tx_data_p)
        $fatal(1, "TMDS data differential polarity violation");

      shift_clk = {tmds_tx_clk_p, shift_clk[9:1]};
      shift_d0 = {tmds_tx_data_p[0], shift_d0[9:1]};
      shift_d1 = {tmds_tx_data_p[1], shift_d1[9:1]};
      shift_d2 = {tmds_tx_data_p[2], shift_d2[9:1]};

      if (shift_clk === 10'b1111100000) begin
        clk_match_seen = clk_match_seen + 1;
        // Skip first 32 symbols after PHY reset release so OSERDES pipeline stabilizes.
        if (clk_match_seen > 32 && dumped < dump_limit) begin
          $fwrite(fd, "%03x %03x %03x\n", shift_d0, shift_d1, shift_d2);
          dumped = dumped + 1;
          if (dumped == dump_limit) begin
            $fclose(fd);
            $display("WIRE_DUMP_DONE profile=%0d hdmi=%0b ycc=%0b range=%0d fs=%0d symbols=%0d out=%s",
                     MODE_PROFILE, HDMI_MODE, YCBCR_MODE, YCC_RANGE, AUDIO_HZ, dumped, out_path);
            $finish;
          end
        end
      end
    end
  end
endmodule
