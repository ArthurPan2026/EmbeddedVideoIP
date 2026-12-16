`timescale 1ns/1ps
module tb_cts_protocol_full_compliance;
  localparam int PROFILE_COUNT = 9;
  localparam int LINK_CASES = 16;
  localparam int CASE_COUNT = PROFILE_COUNT * LINK_CASES;
  bit pixel_clk, serial_clk, sample_clk;
  bit [LINK_CASES-1:0] enabled, running;
  logic [3:0] profile;
  wire [LINK_CASES-1:0] done, passed;
  bit [CASE_COUNT-1:0] selected, covered;
  int requested_case = -1;
  int completed;

  // 像素、DDR 和接收采样相位与项目现有发送器行为模型一致。
  always #500 pixel_clk = ~pixel_clk;
  initial begin #25; forever #100 serial_clk = ~serial_clk; end
  initial begin #10; sample_clk = 1; forever #50 sample_clk = ~sample_clk; end

  for (genvar link = 0; link < LINK_CASES; link++) begin : g_link
    localparam int MODE = link == 0 ? 0 : 1 + (link-1)/5;
    localparam int RATE_INDEX = link == 0 ? 2 : (link-1)%5;
    localparam int RATE_HZ = RATE_INDEX == 0 ? 32_000 : RATE_INDEX == 1 ? 44_100 :
                             RATE_INDEX == 2 ? 48_000 : RATE_INDEX == 3 ? 96_000 : 192_000;
    // 采样率、颜色格式和 YCbCr 范围都是发送器编译参数。
    // 一次只驱动一组时钟，避免未选中的实例参与每个串行位事件。
    cts_protocol_steady_case #(.MODE(MODE), .RATE_HZ(RATE_HZ)) probe (
      .pixel_clk(pixel_clk & enabled[link]), .serial_clk(serial_clk & enabled[link]),
      .sample_clk(sample_clk & enabled[link]), .profile(profile), .resetn(running[link]),
      .done(done[link]), .passed(passed[link])
    );
  end

  initial begin
    void'($value$plusargs("CTS_MATRIX_CASE=%d", requested_case));
    if (requested_case < -1 || requested_case >= CASE_COUNT)
      $fatal(1, "CTS_MATRIX_CASE must be -1 or in 0..%0d", CASE_COUNT-1);
    for (int p = 0; p < PROFILE_COUNT; p++) begin
      for (int link = 0; link < LINK_CASES; link++) begin
        int case_id;
        case_id = p*LINK_CASES + link;
        if (requested_case < 0 || requested_case == case_id) begin
          selected[case_id] = 1;
          @(negedge pixel_clk);
          profile = 4'(p);
          #5 enabled[link] = 1;
          repeat (5) @(negedge pixel_clk);
          #5 running[link] = 1;
          wait (done[link]);
          completed++;
          covered[case_id] = passed[link];
          @(negedge pixel_clk);
          #5 running[link] = 0;
          repeat (2) @(negedge pixel_clk);
          #5 enabled[link] = 0;
        end
      end
    end
    $display("CTS_MATRIX_COVERAGE selected=%0d completed=%0d passed=%0d total=%0d pass_mask=%016h",
             $countones(selected), completed, $countones(covered), CASE_COUNT, covered);
    if (covered !== selected)
      $fatal(1, "CTS steady matrix has failing cases: fail_mask=%016h", selected & ~covered);
    if (requested_case == -1) begin
      $display("FUNCTIONAL_COVERAGE_PASS: 9 VIC x (DVI + 3 HDMI formats x 5 LPCM rates) = 144/144");
      $display("TEST_PASS: tb_cts_protocol_full_compliance");
    end else
      $display("CTS_MATRIX_SUBSET_PASS id=%0d", requested_case);
    $finish;
  end
endmodule

module cts_protocol_steady_case #(
  parameter int MODE = 0,  // 0=DVI，1=HDMI RGB，2=YCbCr Limited，3=YCbCr Full
  parameter int RATE_HZ = 48_000
) (
  input logic pixel_clk, serial_clk, sample_clk, resetn,
  input logic [3:0] profile,
  output bit done, passed
);
  localparam bit HDMI = MODE != 0;
  localparam bit YCBCR = MODE >= 2;
  localparam bit FULL_YCC = MODE == 3;
  localparam string MODE_NAME = MODE == 0 ? "DVI" : MODE == 1 ? "HDMI_RGB" :
                               MODE == 2 ? "HDMI_YCBCR444_LIMITED" : "HDMI_YCBCR444_FULL";
  localparam logic [47:0] STEREO = 48'hE54321_123456;
  localparam int ACR_N = RATE_HZ == 32_000 ? 4096 : RATE_HZ == 44_100 ? 6272 :
                       RATE_HZ == 96_000 ? 12288 : RATE_HZ == 192_000 ? 24576 : 6144;
  localparam logic [3:0] IEC_FS = RATE_HZ == 32_000 ? 4'h3 : RATE_HZ == 44_100 ? 4'h0 :
                                RATE_HZ == 96_000 ? 4'hA : RATE_HZ == 192_000 ? 4'hE : 4'h2;
  localparam int RATE_INDEX = RATE_HZ == 32_000 ? 0 : RATE_HZ == 44_100 ? 1 :
                             RATE_HZ == 48_000 ? 2 : RATE_HZ == 96_000 ? 3 : 4;
  int h_total, h_active, h_sync_start, h_sync_width, pclk_hz, case_id;
  int x, audio_phase, cycle_count, handshakes;
  int bad_fields, bad_pixels, good_pcm, iec_frame;
  logic [3:0] iec_left_fs, iec_right_fs;
  bit iec_aligned, iec_checked;
  bit [2:0] video_vectors;
  logic [7:0] vic, last_avi_vic;
  logic [23:0] video_rbg, expected_black, expected_white, expected_red;
  logic video_de, hsync, vsync, pcm_valid, pcm_ready;
  bit rx_resetn;
  wire tmds_clk_p, tmds_clk_n, locked;
  wire [2:0] tmds_data_p, tmds_data_n;
  wire [31:0] errors, controls, video, video_periods, islands, packets;
  wire [31:0] avi_packets, audio_infos, audio_samples, acr_packets;

  always_comb begin
    case (profile)
      0: begin vic=1; h_total=800; h_active=640; h_sync_start=656; h_sync_width=96; pclk_hz=(64'd50000000*22*54+1180)/(59*40); end
      1: begin vic=4; h_total=1650; h_active=1280; h_sync_start=1390; h_sync_width=40; pclk_hz=74_250_000; end
      2: begin vic=34; h_total=2200; h_active=1920; h_sync_start=2008; h_sync_width=44; pclk_hz=74_250_000; end
      4,5: begin vic=profile==4?2:3; h_total=858; h_active=720; h_sync_start=736; h_sync_width=62; pclk_hz=27_000_000; end
      6,7: begin vic=profile==6?17:18; h_total=864; h_active=720; h_sync_start=732; h_sync_width=64; pclk_hz=27_000_000; end
      8: begin vic=19; h_total=1980; h_active=1280; h_sync_start=1720; h_sync_width=40; pclk_hz=74_250_000; end
      default: begin vic=16; h_total=2200; h_active=1920; h_sync_start=2008; h_sync_width=44; pclk_hz=148_500_000; end
    endcase
    case_id = int'(profile)*16 + (HDMI ? 1+(MODE-1)*5+RATE_INDEX : 0);
    video_de = x < h_active;
    hsync = (x >= h_sync_start && x < h_sync_start+h_sync_width) ^ (h_active < 1280);
    vsync = h_active < 1280;  // 稳态窗口在各模式的前若干有效行内。
    video_rbg = x < h_active/3 ? 24'h000000 : x < 2*h_active/3 ? 24'hFFFFFF : 24'hFF0000;
    if (YCBCR) begin
      // 按 SD BT.601 和 HD BT.709 的 8 位限幅向量验证 Y、Cb、Cr 及三通道的位置。
      expected_black = FULL_YCC ? 24'h808000 : 24'h808010;
      expected_white = FULL_YCC ? 24'h8080FF : 24'h8080EB;
      expected_red = h_active<1280 ? (FULL_YCC ? 24'hFF554D : 24'hF05A52) :
                     (FULL_YCC ? 24'hFF6336 : 24'hF0663F);
    end else if (HDMI && profile != 0) begin
      expected_black = 24'h101010;
      expected_white = 24'hEBEBEB;
      expected_red = 24'hEB1010;
    end else begin
      expected_black = 24'h000000;
      expected_white = 24'hFFFFFF;
      expected_red = 24'hFF0000;
    end
  end

  embedded_video_ip_7series_tx #(
    .ENABLE_HDMI_AUDIO(1'b1), .AUDIO_SAMPLE_RATE_HZ(RATE_HZ),
    .USE_RUNTIME_VIDEO_PROFILE(1), .DYNAMIC_COLOR_MODE(1'b1),
    .COLORIMETRY(1), .YCC_RANGE(FULL_YCC)
  ) dut (
    .pixel_clk(pixel_clk), .serial_clk(serial_clk), .serdes_pixel_clk(pixel_clk),
    .audio_pcm_clk(pixel_clk), .aresetn(resetn), .hdmi_mode_request(HDMI),
    .output_color_ycbcr(YCBCR), .video_rgb(video_rbg), .video_de(video_de),
    .hsync(hsync), .vsync(vsync), .mode_timing_profile(profile),
    .audio_pcm_tdata(STEREO), .audio_pcm_tvalid(pcm_valid), .audio_pcm_tready(pcm_ready),
    .hdmi_audio_enable(HDMI), .audio_mute(1'b0), .audio_gain_q15(17'd32768),
    .tmds_tx_clk_p(tmds_clk_p), .tmds_tx_clk_n(tmds_clk_n),
    .tmds_tx_data_p(tmds_data_p), .tmds_tx_data_n(tmds_data_n),
    .audio_underflow_event(), .audio_overflow_event(), .phy_errors()
  );

  hdmi_14b_cts_scoreboard rx (
    .resetn(rx_resetn), .serial_sample_clk(sample_clk),
    .tmds_clk_p(tmds_clk_p), .tmds_clk_n(tmds_clk_n),
    .tmds_data_p(tmds_data_p), .tmds_data_n(tmds_data_n),
    .locked(locked), .errors(errors), .control_symbols(controls), .video_symbols(video),
    .video_periods(video_periods), .data_islands(islands), .packet_count(packets),
    .avi_packets(avi_packets), .audio_info_packets(audio_infos),
    .audio_sample_packets(audio_samples), .acr_packets(acr_packets), .last_avi_vic(last_avi_vic)
  );

  always @(posedge pixel_clk or negedge resetn) begin
    if (!resetn) begin
      x <= 0;
      cycle_count <= 0;
      audio_phase <= 0;
      pcm_valid <= 0;
      handshakes <= 0;
    end else begin
      x <= x == h_total-1 ? 0 : x+1;
      cycle_count <= cycle_count+1;
      if (HDMI && dut.hdmi_mode_active) begin
        if (audio_phase+RATE_HZ >= pclk_hz) begin
          audio_phase <= audio_phase+RATE_HZ-pclk_hz;
          pcm_valid <= 1;
        end else begin
          audio_phase <= audio_phase+RATE_HZ;
          if (pcm_ready) pcm_valid <= 0;
        end
        if (pcm_valid && pcm_ready) handshakes <= handshakes+1;
      end else begin
        // 保持一个采样周期的初始领先量，让输入 FIFO 先于发送端供数。
        audio_phase <= pclk_hz-RATE_HZ;
        pcm_valid <= 0;
      end
    end
  end

  // 从共享接收器已判定为视频的串行字还原通道值。
  function automatic logic [7:0] decode_lane(input logic [9:0] word_value);
    logic [7:0] q;
    q = word_value[9] ? ~word_value[7:0] : word_value[7:0];
    return q ^ (q << 1) ^ (word_value[8] ? 8'h00 : 8'hFE);
  endfunction

  always @(video) begin : check_video
    logic [23:0] pixel_value;
    #0.001;
    if (rx_resetn && video != 0) begin
      pixel_value = {decode_lane(rx.lane[2]), decode_lane(rx.lane[0]), decode_lane(rx.lane[1])};
      if (pixel_value === expected_black) video_vectors[0] = 1;
      else if (pixel_value === expected_white) video_vectors[1] = 1;
      else if (pixel_value === expected_red) video_vectors[2] = 1;
      else begin
        if (bad_pixels == 0)
          $display("CTS_MATRIX_PIXEL_ERROR id=%0d actual=%06h expected=%06h/%06h/%06h",
                   case_id, pixel_value, expected_black, expected_white, expected_red);
        bad_pixels++;
      end
    end
  end

  task automatic bad_packet(input string reason);
    if (bad_fields == 0)
      $display("CTS_MATRIX_PACKET_ERROR id=%0d header=%08h body0=%016h %s",
               case_id, rx.header, rx.body[0], reason);
    bad_fields++;
  endtask

  // 这些字段在共享接收器通过 BCH 和 InfoFrame 校验和后才进入比较。
  always @(packets) begin : check_packet_fields
    logic [1:0] expected_colorimetry;
    logic [19:0] expected_cts, actual_cts, actual_n;
    logic [55:0] slot_data;
    logic [3:0] slots;
    #0.001;
    if (rx_resetn && HDMI && packets != 0) begin
      case (rx.header[7:0])
        8'h82: begin
          // HDMI 1.4b 6.7.1/8.2.1: RGB 使用格式默认色度(C=00)，YCbCr 按实际矩阵显式标注。
          expected_colorimetry = YCBCR ? (h_active<1280 ? 2'b01 : 2'b10) : 2'b00;
          if (rx.body[0][39:32] !== vic ||
              rx.body[0][14:13] !== (YCBCR ? 2'b10 : 2'b00) ||
              rx.body[0][23:22] !== expected_colorimetry ||
              rx.body[0][21:20] !== ((vic==1 || vic==2 || vic==17) ? 2'b01 : 2'b10) ||
              rx.body[0][27:26] !== 2'b00 ||
              rx.body[0][47:46] !== (FULL_YCC ? 2'b01 : 2'b00))
            bad_packet("AVI VIC/Y/C/M/Q/YQ");
        end
        8'h84: if (rx.body[0][55:8] !== 48'h000000000001 || rx.body[1][31:0] !== 32'h0)
          bad_packet("Audio InfoFrame LPCM/stereo/stream-header fields");
        8'h01: begin
          expected_cts = 20'((64'(pclk_hz)*ACR_N + 64*RATE_HZ)/(128*RATE_HZ));
          actual_cts = {rx.body[0][11:8], rx.body[0][23:16], rx.body[0][31:24]};
          actual_n = {rx.body[0][35:32], rx.body[0][47:40], rx.body[0][55:48]};
          if (actual_n !== 20'(ACR_N) || actual_cts !== expected_cts)
            bad_packet($sformatf("ACR N/CTS=%0d/%0d expected=%0d/%0d", actual_n, actual_cts, ACR_N, expected_cts));
        end
        8'h02: begin
          slots = rx.header[11:8];
          if (!(slots inside {4'h1, 4'h3, 4'h7, 4'hF}) || rx.header[15:12] !== 4'h0)
            bad_packet("LPCM layout-0 sample presence");
          for (int slot = 0; slot < 4; slot++) begin
            if (slots[slot]) begin
              slot_data = rx.body[slot][55:0];
              if (rx.header[20+slot]) begin
                iec_aligned = 1;
                iec_frame = 0;
              end
              if (!rx.header[16+slot]) begin
                if (slot_data[47:0] !== STEREO)
                  bad_packet("LPCM channel words");
                else good_pcm++;
              end
              if ((^{slot_data[23:0], slot_data[51:48]}) !== 1'b0 ||
                  (^{slot_data[47:24], slot_data[55:52]}) !== 1'b0)
                bad_packet("IEC 60958 even parity");
              if (iec_aligned && iec_frame >= 24 && iec_frame <= 27) begin
                iec_left_fs[iec_frame-24] = slot_data[50];
                iec_right_fs[iec_frame-24] = slot_data[54];
                if (iec_frame == 27) begin
                  if (iec_left_fs !== IEC_FS || iec_right_fs !== IEC_FS)
                    bad_packet($sformatf("IEC 60958 Fs=%h/%h expected=%h", iec_left_fs, iec_right_fs, IEC_FS));
                  else iec_checked = 1;
                end
              end
              if (iec_aligned) iec_frame++;
            end
          end
        end
        default: if (rx.header[7:0] !== 8'h00) bad_packet("unexpected packet type");
      endcase
    end
  end

  always @(posedge resetn) begin : run_case
    int max_pixels;
    done = 0;
    passed = 0;
    rx_resetn = 0;
    bad_fields = 0;
    bad_pixels = 0;
    good_pcm = 0;
    iec_frame = 0;
    iec_aligned = 0;
    iec_checked = 0;
    iec_left_fs = '0;
    iec_right_fs = '0;
    video_vectors = '0;
    @(negedge pixel_clk);
    max_pixels = HDMI ? 44*(pclk_hz/RATE_HZ+1)+8*h_total : 6*h_total;
    while ((dut.phy_output_reset !== 1'b0 || dut.hdmi_mode_active !== HDMI) && cycle_count < 3*h_total)
      @(negedge pixel_clk);
    rx_resetn = 1;
    while (cycle_count < max_pixels &&
           !(cycle_count >= 6*h_total && HDMI && iec_checked && good_pcm >= 28 &&
             avi_packets > 0 && audio_infos > 0 && acr_packets > 0))
      @(negedge pixel_clk);
    passed = locked && errors == 0 && controls > 0 && video > 0 &&
             bad_pixels == 0 && video_vectors == 3'b111 && bad_fields == 0 &&
             dut.hdmi_mode_active === HDMI;
    if (HDMI)
      passed &= video_periods > 0 && islands > 0 && packets > 0 && last_avi_vic === vic &&
                avi_packets > 0 && audio_infos > 0 && audio_samples > 0 && acr_packets > 0 &&
                good_pcm >= 28 && iec_checked && handshakes >= 28;
    else
      passed &= video_periods == 0 && islands == 0 && packets == 0;
    $display("CTS_MATRIX_CASE_%s id=%0d VIC=%0d mode=%s rate=%0d pixels=%0d lock=%0b errors=%0d control=%0d video=%0d periods=%0d islands=%0d packets=%0d AVI=%0d AudioInfo=%0d AudioSample=%0d ACR=%0d fields_bad=%0d pixels_bad=%0d vectors=%b PCM=%0d IEC_Fs=%0b",
             passed ? "PASS" : "FAIL", case_id, vic, MODE_NAME, HDMI ? RATE_HZ : 0,
             cycle_count, locked, errors, controls, video, video_periods, islands, packets, avi_packets,
             audio_infos, audio_samples, acr_packets, bad_fields, bad_pixels, video_vectors, good_pcm, iec_checked);
    done = 1;
  end

  always @(negedge resetn) begin
    rx_resetn = 0;
    done = 0;
  end
endmodule
