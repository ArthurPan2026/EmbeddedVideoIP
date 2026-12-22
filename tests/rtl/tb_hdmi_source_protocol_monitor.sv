`timescale 1ns/1ps
module tb_hdmi_source_protocol_monitor;
  localparam integer SIM_PIXEL_HALF_NS=500;
  logic pixel_clk=0, serial_clk=0, aresetn=0;
  logic [1:0] mode_timing_profile=2'd0;
  logic hdmi_mode_request=0, hdmi_audio_enable=0;
  logic [23:0] video_rgb;
  logic video_de, hsync, vsync;
  logic [47:0] audio_pcm_tdata=48'h123456ABCDEF;
  logic audio_pcm_tvalid=1'b0;
  wire audio_pcm_tready;
  integer pixel_x=0, pixel_y=0;
  logic [31:0] h_total, h_active, h_sync_start, h_sync_width;
  logic [31:0] v_total, v_active, v_sync_start, v_sync_width;
  logic hsync_active_level, vsync_active_level, hsync_pulse, vsync_pulse;
  wire [31:0] rgb_video_symbols, rgb_control_symbols, rgb_data_islands;
  wire [31:0] rgb_avi_packets, rgb_audio_info_packets, rgb_audio_sample_packets, rgb_acr_packets;
  wire [31:0] rgb_bch_packets, rgb_terc4_symbols, rgb_serial_symbols, rgb_serial_bits;
  wire [31:0] rgb_quantizer_checks, rgb_video_preambles, rgb_video_guards;
  wire [31:0] rgb_max_control_run, rgb_ecp_events, rgb_max_ecp_gap;
  wire [31:0] rgb_ecp_first_gap, rgb_ecp_tail_gap, rgb_ecp_min_run;
  wire [31:0] rgb_dvi_video_symbols, rgb_dvi_control_symbols, rgb_dvi_errors;
  wire [31:0] ycc_l_video_symbols, ycc_l_control_symbols, ycc_l_data_islands;
  wire [31:0] ycc_l_avi_packets, ycc_l_bch_packets, ycc_l_terc4_symbols, ycc_l_serial_symbols;
  wire [31:0] ycc_l_serial_bits, ycc_l_video_preambles, ycc_l_video_guards;
  wire [31:0] ycc_l_max_control_run, ycc_l_ecp_events, ycc_l_max_ecp_gap;
  wire [31:0] ycc_l_dvi_errors;
  wire [31:0] ycc_f_video_symbols, ycc_f_control_symbols, ycc_f_data_islands;
  wire [31:0] ycc_f_avi_packets, ycc_f_bch_packets, ycc_f_terc4_symbols, ycc_f_serial_symbols;
  wire [31:0] ycc_f_serial_bits, ycc_f_video_preambles, ycc_f_video_guards;
  wire [31:0] ycc_f_max_control_run, ycc_f_ecp_events, ycc_f_max_ecp_gap;
  wire [31:0] ycc_f_dvi_errors;
  integer profile, ecp_window_cycles, mode_wait_cycles;
  logic cts_resetn=0, cts_sample_clk=0;
  wire cts_locked;
  wire [31:0] cts_errors, cts_control, cts_video, cts_video_periods, cts_islands, cts_packets;
  wire [31:0] cts_avi, cts_audio_info, cts_audio_sample, cts_acr;
  wire [7:0] cts_vic;
  logic [23:0] source_rbg_delay [0:15];
  int unsigned serial_pixels_checked = 0;

  // 十一级输入流水、三级编码和一级 PHY 寄存后的源像素。
  always @(posedge pixel_clk) begin
    source_rbg_delay[0] <= video_rgb;
    for (int stage = 1; stage <= 15; stage++)
      source_rbg_delay[stage] <= source_rbg_delay[stage-1];
    #950;
    if (cts_resetn && cts_locked && cts_rx.decoded_de) begin
      if (cts_rx.decoded_rbg !== rgb_case.expected_rgb(source_rbg_delay[15],
                                                        top_expected_vic(profile)))
        $fatal(1, "串行 VIC%0d 像素错误，源=%06h 接收=%06h",
               top_expected_vic(profile), source_rbg_delay[15], cts_rx.decoded_rbg);
      serial_pixels_checked++;
    end else if (!cts_resetn) serial_pixels_checked = 0;
  end

  always #SIM_PIXEL_HALF_NS pixel_clk=~pixel_clk;
  initial begin #25; forever #100 serial_clk=~serial_clk; end
  // 行为模型在像素沿推出第 0 位，随后 DDR 边沿推出其余位。
  // 在像素沿后 10 ns 以及其后每 100 ns 采样一次。
  initial begin #10; cts_sample_clk=1; forever #50 cts_sample_clk=~cts_sample_clk; end

  always_comb begin
    case (mode_timing_profile)
      2'd0: begin h_total=800; h_active=640; h_sync_start=656; h_sync_width=96;
                  hsync_active_level=1'b0; v_total=525; v_active=480;
                  v_sync_start=490; v_sync_width=2; vsync_active_level=1'b0; end
      2'd1: begin h_total=1650; h_active=1280; h_sync_start=1390; h_sync_width=40;
                  hsync_active_level=1'b1; v_total=750; v_active=720;
                  v_sync_start=725; v_sync_width=5; vsync_active_level=1'b1; end
      2'd2: begin h_total=2200; h_active=1920; h_sync_start=2008; h_sync_width=44;
                  hsync_active_level=1'b1; v_total=1125; v_active=1080;
                  v_sync_start=1084; v_sync_width=5; vsync_active_level=1'b1; end
      default: begin h_total=2200; h_active=1920; h_sync_start=2008; h_sync_width=44;
                       hsync_active_level=1'b1; v_total=1125; v_active=1080;
                       v_sync_start=1084; v_sync_width=5; vsync_active_level=1'b1; end
    endcase
    hsync_pulse=(pixel_x>=h_sync_start) && (pixel_x<h_sync_start+h_sync_width);
    vsync_pulse=(pixel_y>=v_sync_start) && (pixel_y<v_sync_start+v_sync_width);
    hsync=hsync_active_level ? hsync_pulse : !hsync_pulse;
    vsync=vsync_active_level ? vsync_pulse : !vsync_pulse;
    video_de=(pixel_x<h_active) && (pixel_y<v_active);
    video_rgb={8'(pixel_x),8'(pixel_y),8'(pixel_x+pixel_y)};
  end

  always_ff @(posedge pixel_clk or negedge aresetn) begin
    if (!aresetn) begin
      pixel_x<=0;
      pixel_y<=0;
    end else if (pixel_x==h_total-1) begin
      pixel_x<=0;
      if (pixel_y==v_total-1) pixel_y<=0;
      else pixel_y<=pixel_y+1;
    end else begin
      pixel_x<=pixel_x+1;
    end
  end

  hdmi_source_protocol_case #(
    .ENABLE_AUDIO(1'b1), .COLOR_MODE(0), .COLORIMETRY(1), .YCC_RANGE(0)
  ) rgb_case (
    .pixel_clk(pixel_clk), .serial_clk(serial_clk), .aresetn(aresetn),
    .mode_timing_profile({2'b0,mode_timing_profile}), .hdmi_mode_request(hdmi_mode_request),
    .hdmi_audio_enable(hdmi_audio_enable), .audio_pcm_tdata(audio_pcm_tdata),
    .audio_pcm_tvalid(audio_pcm_tvalid), .audio_pcm_tready(audio_pcm_tready),
    .video_rgb(video_rgb), .video_de(video_de), .hsync(hsync), .vsync(vsync),
    .video_symbols(rgb_video_symbols), .control_symbols(rgb_control_symbols),
    .data_islands(rgb_data_islands), .avi_packets(rgb_avi_packets),
    .audio_info_packets(rgb_audio_info_packets), .audio_sample_packets(rgb_audio_sample_packets),
    .acr_packets(rgb_acr_packets), .bch_packets(rgb_bch_packets), .terc4_symbols(rgb_terc4_symbols),
    .serial_symbols(rgb_serial_symbols), .serial_bits(rgb_serial_bits),
    .quantizer_checks(rgb_quantizer_checks), .video_preambles(rgb_video_preambles),
    .video_guards(rgb_video_guards), .max_control_run(rgb_max_control_run),
    .ecp_events(rgb_ecp_events), .max_ecp_gap(rgb_max_ecp_gap),
    .ecp_first_gap(rgb_ecp_first_gap), .ecp_tail_gap(rgb_ecp_tail_gap),
    .ecp_min_run(rgb_ecp_min_run),
    .dvi_video_symbols(rgb_dvi_video_symbols), .dvi_control_symbols(rgb_dvi_control_symbols),
    .dvi_errors(rgb_dvi_errors)
  );

  hdmi_14b_cts_scoreboard #(.MEASURE_TIMING(1'b1), .DECODE_VIDEO(1'b1)) cts_rx (
    .resetn(cts_resetn), .serial_sample_clk(cts_sample_clk),
    .tmds_clk_p(rgb_case.tmds_tx_clk_p), .tmds_clk_n(rgb_case.tmds_tx_clk_n),
    .tmds_data_p(rgb_case.tmds_tx_data_p), .tmds_data_n(rgb_case.tmds_tx_data_n),
    .locked(cts_locked), .errors(cts_errors), .control_symbols(cts_control),
    .video_symbols(cts_video), .video_periods(cts_video_periods), .data_islands(cts_islands),
    .packet_count(cts_packets), .avi_packets(cts_avi), .audio_info_packets(cts_audio_info),
    .audio_sample_packets(cts_audio_sample), .acr_packets(cts_acr), .last_avi_vic(cts_vic)
  );

  function automatic integer expected_profile_pclk(input integer profile_id);
    case (profile_id)
      0: expected_profile_pclk=25_169_492;
      1,2: expected_profile_pclk=74_250_000;
      default: expected_profile_pclk=148_500_000;
    endcase
  endfunction

  integer audio_sample_phase=0;
  always_ff @(posedge pixel_clk or negedge aresetn) begin
    if (!aresetn) begin
      audio_sample_phase<=0;
      audio_pcm_tvalid<=1'b0;
    end else if (!(hdmi_audio_enable && rgb_case.dut.hdmi_mode_active)) begin
      audio_sample_phase<=0;
      audio_pcm_tvalid<=1'b0;
    end else if (audio_pcm_tvalid && !audio_pcm_tready) begin
      audio_pcm_tvalid<=1'b1;
    end else if (audio_sample_phase+48_000 >= expected_profile_pclk(profile)) begin
      audio_sample_phase<=audio_sample_phase+48_000-expected_profile_pclk(profile);
      audio_pcm_tvalid<=1'b1;
    end else begin
      audio_sample_phase<=audio_sample_phase+48_000;
      audio_pcm_tvalid<=1'b0;
    end
  end

  function automatic logic [7:0] top_expected_vic(input integer profile_id);
    case (profile_id)
      0: top_expected_vic=8'd1;
      1: top_expected_vic=8'd4;
      2: top_expected_vic=8'd34;
      default: top_expected_vic=8'd16;
    endcase
  endfunction

  task automatic wait_profile_ready(input integer profile_id);
    begin
      mode_wait_cycles=0;
      while (!(rgb_case.dut.active_profile_valid &&
               rgb_case.dut.active_video_vic===top_expected_vic(profile_id) &&
               rgb_case.dut.pixel_aresetn && rgb_case.dut.tmds_serializer_aresetn &&
               !rgb_case.dut.phy_output_reset) && mode_wait_cycles<96) begin
        @(posedge pixel_clk); mode_wait_cycles=mode_wait_cycles+1;
      end
      if (mode_wait_cycles>=96)
        $fatal(1,"TX profile/serializer not ready: profile=%0d req=%b active=%b valid=%b VIC=%0d pixel_reset=%b serializer_resetn=%b phy_reset=%b x=%0d HSync=%b",
               profile_id,hdmi_mode_request,rgb_case.dut.hdmi_mode_active,
               rgb_case.dut.active_profile_valid,rgb_case.dut.active_video_vic,
               rgb_case.dut.pixel_aresetn,rgb_case.dut.tmds_serializer_aresetn,
               rgb_case.dut.phy_output_reset,pixel_x,hsync);
    end
  endtask

  task automatic wait_hdmi_active(input integer profile_id);
    begin
      mode_wait_cycles=0;
      while (rgb_case.dut.hdmi_mode_active!==1'b1 &&
             mode_wait_cycles<(h_total+100)) begin
        @(posedge pixel_clk); mode_wait_cycles=mode_wait_cycles+1;
      end
      if (rgb_case.dut.hdmi_mode_active!==1'b1)
        $fatal(1,"HDMI mode did not activate: profile=%0d req=%b active=%b valid=%b VIC=%0d pixel_reset=%b timing_locked=%b x=%0d HSync=%b",
               profile_id,hdmi_mode_request,rgb_case.dut.hdmi_mode_active,
               rgb_case.dut.active_profile_valid,rgb_case.dut.active_video_vic,
               rgb_case.dut.pixel_aresetn,rgb_case.dut.u_line_slot_scheduler.timing_locked,
               pixel_x,hsync);
    end
  endtask

  task automatic check_serial_timing(input bit hdmi, input logic [7:0] vic);
    int unsigned expected_h_high, expected_v_high, limit;
    expected_h_high = hsync_active_level ? h_sync_width : h_total - h_sync_width;
    expected_v_high = (vsync_active_level ? v_sync_width : v_total - v_sync_width) * h_total;
    if (serial_pixels_checked < h_active ||
        cts_rx.measured_h_active != h_active || cts_rx.measured_h_total != h_total ||
        cts_rx.measured_h_high != expected_h_high ||
        cts_rx.measured_frame_pixels != h_total * v_total ||
        cts_rx.measured_v_high_pixels != expected_v_high || cts_rx.measured_v_active != v_active)
      $fatal(1, "串行 VIC%0d 时序错误 H_ACTIVE=%0d H_TOTAL=%0d HS_HIGH=%0d FRAME_PIXELS=%0d VS_HIGH_PIXELS=%0d V_ACTIVE=%0d",
             vic, cts_rx.measured_h_active, cts_rx.measured_h_total, cts_rx.measured_h_high,
             cts_rx.measured_frame_pixels, cts_rx.measured_v_high_pixels, cts_rx.measured_v_active);
    if (hdmi) begin
      limit = 2*h_total*v_total;
      if (cts_rx.last_avi_tick == 0 || cts_rx.max_avi_gap > limit ||
          cts_rx.tick - cts_rx.last_avi_tick > limit || cts_rx.last_audio_info_tick == 0 ||
          cts_rx.max_audio_info_gap > limit || cts_rx.tick - cts_rx.last_audio_info_tick > limit)
        $fatal(1, "串行 VIC%0d InfoFrame 间隔错误 AVI=%0d/%0d Audio=%0d/%0d limit=%0d",
               vic, cts_rx.max_avi_gap, cts_rx.tick - cts_rx.last_avi_tick,
               cts_rx.max_audio_info_gap, cts_rx.tick - cts_rx.last_audio_info_tick, limit);
      limit = expected_profile_pclk(profile)/20;
      if (cts_rx.last_ecp == 0 || cts_rx.max_ecp_gap > limit ||
          cts_rx.tick - cts_rx.last_ecp > limit)
        $fatal(1, "串行 VIC%0d ECP 间隔错误 first/max=%0d tail=%0d limit=%0d",
               vic, cts_rx.max_ecp_gap, cts_rx.tick - cts_rx.last_ecp, limit);
      if (cts_rx.min_control_period < 12)
        $fatal(1, "串行 VIC%0d 普通控制段不足：实测=%0d 要求=12 结束=%0d",
               vic, cts_rx.min_control_period, cts_rx.min_control_end);
    end
    $display("MODEL_EQUIVALENT_SERIAL_TIMING_PASS: HDMI=%0b VIC%0d %0dx%0d total=%0dx%0d HS=%0d/%0b VS=%0d/%0b pixels=%0d control_min=%0d ECP_gap=%0d AVI_gap=%0d AudioInfo_gap=%0d",
             hdmi, vic, h_active, v_active, h_total, v_total, h_sync_width, hsync_active_level,
             v_sync_width, vsync_active_level, serial_pixels_checked, cts_rx.min_control_period,
             cts_rx.max_ecp_gap, cts_rx.max_avi_gap, cts_rx.max_audio_info_gap);
  endtask

  task automatic check_dvi_profile;
    begin
      if (!cts_locked || cts_errors!=0 || cts_control==0 || cts_video==0 ||
          cts_video_periods!=0 || cts_islands!=0 || cts_packets!=0)
        $fatal(1,"串行 DVI 检查失败 lock=%b errors=%0d control=%0d video=%0d periods=%0d islands=%0d packets=%0d",
               cts_locked,cts_errors,cts_control,cts_video,cts_video_periods,cts_islands,cts_packets);
      $display("MODEL_EQUIVALENT_SERIAL_DVI_PASS: control=%0d video=%0d",cts_control,cts_video);
      if (rgb_dvi_errors!=0 || rgb_data_islands!=0)
        $fatal(1,"DVI stream leaked HDMI data-island/framing symbols: errors=%0d islands=%0d",
               rgb_dvi_errors,rgb_data_islands);
      $display("MODEL_EQUIVALENT_DVI_PASS: observed HDMI-mode-disabled lane stream; detected data-island leaks=%0d",
               rgb_dvi_errors);
    end
  endtask

  task automatic check_hdmi_profile(input integer profile_id, input logic [7:0] vic);
    integer ecp_window_cycles;
    begin
      if (!cts_locked || cts_errors!=0 || cts_control==0 || cts_video==0 || cts_video_periods==0 ||
          cts_islands==0 || cts_packets==0 || cts_avi==0 || cts_vic!==vic ||
          cts_audio_info==0 || cts_audio_sample==0 || cts_acr==0)
        $fatal(1,"串行 HDMI VIC%0d 检查失败 lock=%b errors=%0d control=%0d video=%0d/%0d islands=%0d packets=%0d AVI=%0d/%0d audio=%0d/%0d/%0d",
               vic,cts_locked,cts_errors,cts_control,cts_video,cts_video_periods,cts_islands,cts_packets,
               cts_avi,cts_vic,cts_audio_info,cts_audio_sample,cts_acr);
      $display("MODEL_EQUIVALENT_SERIAL_HDMI_PASS: VIC%0d islands=%0d BCH_packets=%0d AVI=%0d audio=%0d/%0d/%0d",
               vic,cts_islands,cts_packets,cts_avi,cts_audio_info,cts_audio_sample,cts_acr);
      ecp_window_cycles=expected_profile_pclk(profile_id)/20;
      if (rgb_data_islands==0 || rgb_avi_packets==0) begin
        $display("MODEL_EQUIVALENT_SOURCE_TRACE: VIC%0d request=%b mode=%b profile_valid=%b active_VIC=%0d pixel_reset=%b serializer_resetn=%b phy_reset=%b DE=%b HS=%b line_prepare=%b packet_valid=%b packet_ready=%b packet_loaded=%b packet_active=%b packet_start=%b packet_cancel=%b symbol_mode=%0d timing_locked=%b phase_active=%b phase_count=%0d x_count=%0d",
                 vic,hdmi_mode_request,rgb_case.dut.hdmi_mode_active,
                 rgb_case.dut.active_profile_valid,rgb_case.dut.active_video_vic,
                 rgb_case.dut.pixel_aresetn,rgb_case.dut.tmds_serializer_aresetn,
                 rgb_case.dut.phy_output_reset,video_de,hsync,rgb_case.dut.line_prepare,
                 rgb_case.dut.packet_valid,rgb_case.dut.packet_ready,
                 rgb_case.dut.packet_loaded,rgb_case.dut.packet_active,
                 rgb_case.dut.packet_start,rgb_case.dut.packet_cancel,
                 rgb_case.dut.symbol_mode,rgb_case.dut.u_line_slot_scheduler.timing_locked,
                 rgb_case.dut.u_line_slot_scheduler.phase_active,
                 rgb_case.dut.u_line_slot_scheduler.phase_count,
                 rgb_case.dut.u_line_slot_scheduler.x_count);
        $fatal(1,"VIC%0d missing HDMI data islands/decoded AVI InfoFrame: islands=%0d AVI=%0d audio_info/sample/ACR=%0d/%0d/%0d",vic,rgb_data_islands,rgb_avi_packets,rgb_audio_info_packets,rgb_audio_sample_packets,rgb_acr_packets);
      end
      if (rgb_video_symbols==0 || rgb_control_symbols==0 ||
          rgb_video_preambles==0 || rgb_video_guards==0)
        $fatal(1,"VIC%0d missing video/control preamble/guard coverage",vic);
      if (rgb_audio_info_packets==0 || rgb_audio_sample_packets==0 || rgb_acr_packets==0)
        $fatal(1,"VIC%0d missing integrated Audio InfoFrame/sample/ACR packet stream: %0d/%0d/%0d",
               vic,rgb_audio_info_packets,rgb_audio_sample_packets,rgb_acr_packets);
      if (rgb_bch_packets<rgb_data_islands)
        $fatal(1,"VIC%0d BCH validation count did not cover every data island",vic);
      if (rgb_serial_symbols<100 || rgb_serial_bits<1000)
        $fatal(1,"VIC%0d serialized-lane samples are insufficient",vic);
      if (rgb_quantizer_checks<100)
        $fatal(1,"VIC%0d RGB default-quantizer checks are insufficient: %0d",vic,rgb_quantizer_checks);
      if (rgb_max_control_run<32 || rgb_ecp_min_run<32)
        $fatal(1,"VIC%0d ECP run shorter than 32 TPIXEL: max=%0d min_detected=%0d",
               vic,rgb_max_control_run,rgb_ecp_min_run);
      if (rgb_ecp_events<2 || rgb_ecp_first_gap>ecp_window_cycles ||
          rgb_max_ecp_gap>ecp_window_cycles || rgb_ecp_tail_gap>ecp_window_cycles)
        $fatal(1,"VIC%0d ECP cadence failed: events=%0d first=%0d gap=%0d tail=%0d limit=%0d TPIXEL",
               vic,rgb_ecp_events,rgb_ecp_first_gap,rgb_max_ecp_gap,
               rgb_ecp_tail_gap,ecp_window_cycles);
      $display("MODEL_EQUIVALENT_PROFILE_PASS: VIC%0d observed_window=%0d TPIXEL (50ms nominal), islands=%0d AVI=%0d audio(info/sample/ACR)=%0d/%0d/%0d BCH=%0d ECP(min=%0d first=%0d gap=%0d tail=%0d) TPIXEL",
               vic,ecp_window_cycles,rgb_data_islands,rgb_avi_packets,
               rgb_audio_info_packets,rgb_audio_sample_packets,rgb_acr_packets,
               rgb_bch_packets,rgb_ecp_min_run,rgb_ecp_first_gap,
               rgb_max_ecp_gap,rgb_ecp_tail_gap);
    end
  endtask

  initial begin
    repeat(5) @(posedge pixel_clk);
    for (profile=0; profile<4; profile=profile+1) begin
      @(negedge pixel_clk);
      aresetn=1'b0;
      mode_timing_profile=2'(profile);
      if (profile==0) begin
        hdmi_mode_request=1'b0;
        hdmi_audio_enable=1'b0;
      end else begin
        hdmi_mode_request=1'b1;
        hdmi_audio_enable=1'b1;
      end
      repeat(5) @(posedge pixel_clk);
      @(negedge pixel_clk);
      aresetn=1'b1;
      repeat(8) @(posedge pixel_clk);
      wait_profile_ready(profile);
      if (profile==0) begin
        wait (rgb_case.dut.hdmi_mode_active===1'b0);
        cts_resetn=1'b1;
        repeat(2*v_total*h_total) @(posedge pixel_clk);
        @(negedge pixel_clk);
        #1;
        check_dvi_profile();
        check_serial_timing(1'b0, 8'd1);
        cts_resetn=1'b0;
        hdmi_mode_request=1'b1;
        hdmi_audio_enable=1'b1;
      end
      wait_hdmi_active(profile);
      cts_resetn=1'b1;
      ecp_window_cycles=expected_profile_pclk(profile)/20;
      // VIC 34 的标称 50 ms 窗口可能只包含一次 VSYNC 上升沿。
      if (ecp_window_cycles < 2*v_total*h_total) ecp_window_cycles=2*v_total*h_total;
      repeat(ecp_window_cycles+(4*h_total)) @(posedge pixel_clk);
      @(negedge pixel_clk);
      #1;
      check_hdmi_profile(profile,top_expected_vic(profile));
      check_serial_timing(1'b1, top_expected_vic(profile));
      cts_resetn=1'b0;
    end
    $display("MODEL_EQUIVALENT_PASS: independent TMDS symbol, packet/BCH, HDMI/DVI, AVI quantization, ECP, serialized-lane checks; not official HDMI CTS");
    $finish;
  end
endmodule

module hdmi_source_protocol_case #(
  parameter bit ENABLE_AUDIO=1'b0,
  parameter integer COLOR_MODE=0,
  parameter integer COLORIMETRY=1,
  parameter integer YCC_RANGE=0
) (
  input logic pixel_clk, serial_clk, aresetn,
  input logic [3:0] mode_timing_profile,
  input logic hdmi_mode_request, hdmi_audio_enable,
  input logic [47:0] audio_pcm_tdata,
  input logic audio_pcm_tvalid,
  output logic audio_pcm_tready,
  input logic [23:0] video_rgb,
  input logic video_de, hsync, vsync,
  output logic [31:0] video_symbols, control_symbols, data_islands,
  output logic [31:0] avi_packets, audio_info_packets, audio_sample_packets, acr_packets,
  output logic [31:0] bch_packets, terc4_symbols, serial_symbols, serial_bits,
  output logic [31:0] quantizer_checks, video_preambles, video_guards,
  output logic [31:0] max_control_run, ecp_events, max_ecp_gap,
  output logic [31:0] ecp_first_gap, ecp_tail_gap, ecp_min_run,
  output logic [31:0] dvi_video_symbols, dvi_control_symbols, dvi_errors
);
  localparam logic [2:0] MODE_VIDEO=3'd1;
  localparam logic [2:0] MODE_VIDEO_PREAMBLE=3'd2;
  localparam logic [9:0] CONTROL_00=10'b1101010100;
  localparam logic [9:0] CONTROL_01=10'b0010101011;
  localparam logic [9:0] VIDEO_GUARD_L0_L2=10'b1011001100;
  localparam logic [9:0] VIDEO_GUARD_L1=10'b0100110011;
  localparam logic [9:0] DATA_GUARD_L1_L2=10'b0100110011;
  localparam integer DATA_IDLE=0, DATA_PREAMBLE=1, DATA_GUARD_A=2,
                     DATA_GUARD_B=3, DATA_PAYLOAD=4, DATA_TRAIL_A=5, DATA_TRAIL_B=6;
  localparam integer VIDEO_IDLE=0, VIDEO_PRE=1, VIDEO_GUARD=2;
  logic tmds_tx_clk_p, tmds_tx_clk_n;
  logic [2:0] tmds_tx_data_p, tmds_tx_data_n;
  logic audio_underflow_event, audio_overflow_event;
  wire [1:0] phy_errors;
  integer data_state=DATA_IDLE, data_preamble_count=0, data_payload_index=0;
  integer video_state=VIDEO_IDLE, video_preamble_count=0, video_guard_count=0;
  integer control_run=0, pixel_tick=0, last_ecp_tick=-1;
  logic hdmi_active_d1=1'b0;
  logic [31:0] packet_header_bch=32'd0;
  logic [63:0] packet_sub_bch [0:3];
  logic [1023:0] legal_video_codebook='0;
  logic [29:0] serial_expected_word=30'd0;
  logic [9:0] clock_pattern=10'b1111100000;
  integer serial_bit_index=0, sample_count_in_packet=0;
  logic serial_word_valid=1'b0;
  logic [9:0] lane0, lane1, lane2;
  logic [3:0] terc0, terc1, terc2;
  logic dvi_terc0, dvi_terc1, dvi_terc2;
  integer i, slot, interval;
  integer phy_was_released, protocol_warmup=0;
  logic [23:0] rgb_pipe [0:10];
  logic [7:0] rgb_vic_pipe [0:10];
  integer rgb_pipe_index;

  // 像素和采样当拍的链路模式一起延迟，覆盖 HDMI/DVI 切换边界。
  always_ff @(posedge pixel_clk or negedge aresetn) begin
    if (!aresetn) begin
      for (rgb_pipe_index = 0; rgb_pipe_index <= 10; rgb_pipe_index = rgb_pipe_index + 1) begin
        rgb_pipe[rgb_pipe_index] <= 24'd0;
        rgb_vic_pipe[rgb_pipe_index] <= 8'd1;
      end
    end else begin
      rgb_pipe[0] <= video_rgb;
      rgb_vic_pipe[0] <= dut.hdmi_mode_active ? expected_vic(mode_timing_profile) : 8'd1;
      for (rgb_pipe_index = 1; rgb_pipe_index <= 10; rgb_pipe_index = rgb_pipe_index + 1) begin
        rgb_pipe[rgb_pipe_index] <= rgb_pipe[rgb_pipe_index-1];
        rgb_vic_pipe[rgb_pipe_index] <= rgb_vic_pipe[rgb_pipe_index-1];
      end
    end
  end

  embedded_video_ip_7series_tx #(
    .ENABLE_HDMI_AUDIO(ENABLE_AUDIO), .PIXEL_CLOCK_HZ(1_000_000),
    .AUDIO_SAMPLE_RATE_HZ(48_000), .USE_RUNTIME_VIDEO_PROFILE(1),
    .VGA_PROFILE_CLOCK_HZ(25_169_492), .HD_PROFILE_CLOCK_HZ(74_250_000),
    .OUTPUT_COLOR_MODE(COLOR_MODE), .COLORIMETRY(COLORIMETRY),
    .YCC_RANGE(YCC_RANGE), .OUTPUT_COLOR_DEPTH(8)
  ) dut (
    .pixel_clk(pixel_clk), .serial_clk(serial_clk), .serdes_pixel_clk(pixel_clk),
    .audio_pcm_clk(pixel_clk), .aresetn(aresetn),
    .hdmi_mode_request(hdmi_mode_request),
    .output_color_ycbcr(1'b0),
    .video_rgb(video_rgb), .video_de(video_de), .hsync(hsync), .vsync(vsync),
    .mode_timing_profile(mode_timing_profile),
    .audio_pcm_tdata(audio_pcm_tdata), .audio_pcm_tvalid(audio_pcm_tvalid),
    .audio_pcm_tready(audio_pcm_tready), .hdmi_audio_enable(hdmi_audio_enable),
    .audio_mute(1'b0), .audio_gain_q15(17'd32768),
    .tmds_tx_clk_p(tmds_tx_clk_p), .tmds_tx_clk_n(tmds_tx_clk_n),
    .tmds_tx_data_p(tmds_tx_data_p), .tmds_tx_data_n(tmds_tx_data_n),
    .audio_underflow_event(audio_underflow_event),
    .audio_overflow_event(audio_overflow_event), .phy_errors(phy_errors)
  );

  function automatic logic is_control_symbol(input logic [9:0] symbol);
    case (symbol)
      10'b1101010100,10'b0010101011,10'b0101010100,10'b1010101011:
        is_control_symbol=1'b1;
      default: is_control_symbol=1'b0;
    endcase
  endfunction

  function automatic logic [9:0] control_symbol_for_sync(input logic [1:0] sync);
    case (sync)
      2'b00: control_symbol_for_sync=10'b1101010100;
      2'b01: control_symbol_for_sync=10'b0010101011;
      2'b10: control_symbol_for_sync=10'b0101010100;
      default: control_symbol_for_sync=10'b1010101011;
    endcase
  endfunction

  function automatic logic decode_terc4(input logic [9:0] symbol,
                                         output logic [3:0] nibble);
    begin
      decode_terc4=1'b1;
      case (symbol)
        10'b1010011100: nibble=4'h0;
        10'b1001100011: nibble=4'h1;
        10'b1011100100: nibble=4'h2;
        10'b1011100010: nibble=4'h3;
        10'b0101110001: nibble=4'h4;
        10'b0100011110: nibble=4'h5;
        10'b0110001110: nibble=4'h6;
        10'b0100111100: nibble=4'h7;
        10'b1011001100: nibble=4'h8;
        10'b0100111001: nibble=4'h9;
        10'b0110011100: nibble=4'hA;
        10'b1011000110: nibble=4'hB;
        10'b1010001110: nibble=4'hC;
        10'b1001110001: nibble=4'hD;
        10'b0101100011: nibble=4'hE;
        10'b1011000011: nibble=4'hF;
        default: begin nibble=4'h0; decode_terc4=1'b0; end
      endcase
    end
  endfunction

  function automatic logic [9:0] model_video_symbol(input logic [7:0] value,
                                                      input integer disparity);
    logic [8:0] q_m;
    logic use_xnor;
    logic [9:0] symbol;
    integer value_ones, q_m_ones, dc_bias, bit_no;
    begin
      value_ones=0;
      for (bit_no=0; bit_no<8; bit_no=bit_no+1)
        value_ones=value_ones+value[bit_no];
      use_xnor=(value_ones>4) || ((value_ones==4) && !value[0]);
      q_m='0;
      q_m[0]=value[0];
      for (bit_no=1; bit_no<8; bit_no=bit_no+1)
        q_m[bit_no]=use_xnor ? ~(q_m[bit_no-1]^value[bit_no]) :
                               (q_m[bit_no-1]^value[bit_no]);
      q_m[8]=!use_xnor;
      q_m_ones=0;
      for (bit_no=0; bit_no<8; bit_no=bit_no+1)
        q_m_ones=q_m_ones+q_m[bit_no];
      dc_bias=8-(2*q_m_ones);
      if ((disparity==0) || (q_m_ones==4)) begin
        if (!q_m[8]) symbol={1'b1,1'b0,~q_m[7:0]};
        else symbol={1'b0,1'b1,q_m[7:0]};
      end else if (((disparity>0)&&(q_m_ones>4)) ||
                   ((disparity<0)&&(q_m_ones<4))) begin
        symbol={1'b1,q_m[8],~q_m[7:0]};
      end else begin
        symbol={1'b0,q_m[8],q_m[7:0]};
      end
      model_video_symbol=symbol;
    end
  endfunction

  function automatic logic [7:0] bch24(input logic [23:0] data_bits);
    logic [7:0] work;
    logic feedback;
    integer bit_no;
    begin
      work=8'h00;
      for (bit_no=0; bit_no<24; bit_no=bit_no+1) begin
        feedback=work[0]^data_bits[bit_no];
        work=work>>1;
        if (feedback) work=work^8'h83;
      end
      bch24=work;
    end
  endfunction

  function automatic logic [7:0] bch56(input logic [55:0] data_bits);
    logic [7:0] work;
    logic feedback;
    integer bit_no;
    begin
      work=8'h00;
      for (bit_no=0; bit_no<56; bit_no=bit_no+1) begin
        feedback=work[0]^data_bits[bit_no];
        work=work>>1;
        if (feedback) work=work^8'h83;
      end
      bch56=work;
    end
  endfunction

  function automatic logic [7:0] full_to_limited(input logic [7:0] value);
    integer product;
    begin
      product=(value*219)+127;
      full_to_limited=8'd16+8'(product/255);
    end
  endfunction

  function automatic logic [23:0] expected_rgb(input logic [23:0] rgb,
                                                input logic [7:0] vic);
    begin
      if (vic==8'd1) expected_rgb=rgb;
      else expected_rgb={full_to_limited(rgb[23:16]),
                         full_to_limited(rgb[15:8]),
                         full_to_limited(rgb[7:0])};
    end
  endfunction

  function automatic logic [7:0] expected_vic(input logic [1:0] profile);
    case (profile)
      2'd0: expected_vic=8'd1;
      2'd1: expected_vic=8'd4;
      2'd2: expected_vic=8'd34;
      default: expected_vic=8'd16;
    endcase
  endfunction

  function automatic integer profile_pclk(input logic [1:0] profile);
    case (profile)
      2'd0: profile_pclk=25_169_492;
      2'd1,2'd2: profile_pclk=74_250_000;
      default: profile_pclk=148_500_000;
    endcase
  endfunction

  function automatic logic [7:0] payload_byte(input integer byte_no);
    logic [63:0] block_value;
    begin
      block_value=packet_sub_bch[byte_no/7];
      payload_byte=block_value[(byte_no%7)*8 +: 8];
    end
  endfunction

  // VIC 1 has 1485000/59 TMDS ticks per 48 kHz ACR interval.
  integer vga_remainder;
  function automatic logic [19:0] expected_acr_cts(input logic [1:0] profile);
    logic [63:0] denominator, numerator;
    begin
      denominator=64'd128*64'd48_000;
      numerator=64'(profile_pclk(profile))*64'd6_144+denominator/2;
      expected_acr_cts=20'(numerator/denominator);
    end
  endfunction

  task automatic check_symbols_serial(input integer bit_index);
    begin
      if (tmds_tx_data_p[0]!==serial_expected_word[bit_index] ||
          tmds_tx_data_p[1]!==serial_expected_word[10+bit_index] ||
          tmds_tx_data_p[2]!==serial_expected_word[20+bit_index] ||
          tmds_tx_data_n!==(~tmds_tx_data_p))
        $fatal(1,"serialized TMDS lane bit mismatch at index %0d: expected lanes %b/%b/%b actual %b",
               bit_index,serial_expected_word[bit_index],serial_expected_word[10+bit_index],
               serial_expected_word[20+bit_index],tmds_tx_data_p);
      if (tmds_tx_clk_p!==clock_pattern[bit_index] || tmds_tx_clk_n!==~tmds_tx_clk_p)
        $fatal(1,"serialized TMDS clock lane mismatch at bit %0d",bit_index);
    end
  endtask

  task automatic validate_decoded_packet;
    logic [7:0] checksum;
    logic [7:0] packet_byte_value;
    logic [19:0] received_n, received_cts;
    integer byte_no, sub_no;
    begin
      if (packet_header_bch[31:24]!==bch24(packet_header_bch[23:0]))
        $fatal(1,"HBCH mismatch for packet header %06h",packet_header_bch[23:0]);
      for (sub_no=0; sub_no<4; sub_no=sub_no+1)
        if (packet_sub_bch[sub_no][63:56]!==bch56(packet_sub_bch[sub_no][55:0]))
          $fatal(1,"SBCH mismatch on subpacket %0d for header %06h",
                 sub_no,packet_header_bch[23:0]);
      bch_packets=bch_packets+1;
      case (packet_header_bch[7:0])
        8'h82: begin
          if (packet_header_bch[15:8]!==8'h02 || packet_header_bch[23:16]!==8'h0D)
            $fatal(1,"AVI InfoFrame HB1/HB2 mismatch: %06h",packet_header_bch[23:0]);
          checksum=packet_header_bch[7:0]+packet_header_bch[15:8]+packet_header_bch[23:16];
          for (byte_no=0; byte_no<13; byte_no=byte_no+1) begin
            packet_byte_value=payload_byte(byte_no);
            checksum=checksum+packet_byte_value;
          end
          if (checksum!==8'h00)
            $fatal(1,"AVI InfoFrame checksum failed for VIC%0d",expected_vic(mode_timing_profile));
          if (packet_sub_bch[0][15:8] !== ((COLOR_MODE==0)?8'h10:8'h50) ||
              packet_sub_bch[0][23:16] !==
                ((COLOR_MODE==0) ?
                  ((expected_vic(mode_timing_profile)==8'd1)?8'h18:8'h28) :
                  ((expected_vic(mode_timing_profile)==8'd1)?8'h98:8'hA8)) ||
              packet_sub_bch[0][31:24] !== 8'h00 ||
              packet_sub_bch[0][39:32] !== expected_vic(mode_timing_profile) ||
              packet_sub_bch[0][47:40] !== ((COLOR_MODE==1 && YCC_RANGE!=0)?8'h40:8'h00))
            $fatal(1,"AVI fields/range mismatch color=%0d vic=%0d PB1..5=%02h/%02h/%02h/%02h/%02h",
                   COLOR_MODE,expected_vic(mode_timing_profile),
                   packet_sub_bch[0][15:8],packet_sub_bch[0][23:16],
                   packet_sub_bch[0][31:24],packet_sub_bch[0][39:32],
                   packet_sub_bch[0][47:40]);
          for (byte_no=13; byte_no<28; byte_no=byte_no+1) begin
            packet_byte_value=payload_byte(byte_no);
            if (packet_byte_value!==8'h00)
              $fatal(1,"AVI unused payload byte %0d is nonzero",byte_no);
          end
          avi_packets=avi_packets+1;
        end
        8'h84: begin
          if (packet_header_bch[15:8]!==8'h01 || packet_header_bch[23:16]!==8'h0A)
            $fatal(1,"Audio InfoFrame HB1/HB2 mismatch: %06h",packet_header_bch[23:0]);
          checksum=packet_header_bch[7:0]+packet_header_bch[15:8]+packet_header_bch[23:16];
          for (byte_no=0; byte_no<28; byte_no=byte_no+1) begin
            packet_byte_value=payload_byte(byte_no);
            checksum=checksum+packet_byte_value;
          end
          if (checksum!==8'h00 || packet_sub_bch[0][15:8]!==8'h01 ||
              packet_sub_bch[0][23:16]!==8'h00)
            $fatal(1,"Audio InfoFrame checksum/channel-count/SF-SS fields failed");
          audio_info_packets=audio_info_packets+1;
        end
        8'h01: begin
          if (packet_header_bch[15:8]!==8'h00 || packet_header_bch[23:16]!==8'h00)
            $fatal(1,"ACR HB1/HB2 must be zero: %06h",packet_header_bch[23:0]);
          received_n={packet_sub_bch[0][35:32],packet_sub_bch[0][47:40],packet_sub_bch[0][55:48]};
          received_cts={packet_sub_bch[0][11:8],packet_sub_bch[0][23:16],packet_sub_bch[0][31:24]};
          if (expected_vic(mode_timing_profile)==1) begin
            vga_remainder = vga_remainder + 1485000 - 59*received_cts;
            if ($isunknown(received_cts) || vga_remainder<0 || vga_remainder>=59)
              $fatal(1,"VGA CTS prefix mismatch at ACR %0d CTS=%0d remainder=%0d",
                     acr_packets,received_cts,vga_remainder);
          end
          if (received_n!==20'd6144 || packet_sub_bch[0][39:36]!==4'b0 ||
              packet_sub_bch[0][15:12]!==4'b0 ||
              (expected_vic(mode_timing_profile)!=1 && received_cts!==expected_acr_cts(mode_timing_profile)) ||
              packet_sub_bch[0][7:0]!==8'h00 ||
              packet_sub_bch[1]!==packet_sub_bch[0] ||
              packet_sub_bch[2]!==packet_sub_bch[0] ||
              packet_sub_bch[3]!==packet_sub_bch[0])
            $fatal(1,"ACR N/CTS mismatch VIC%0d: N=%0d CTS=%0d expected=%0d",
                   expected_vic(mode_timing_profile),received_n,received_cts,
                   expected_acr_cts(mode_timing_profile));
          acr_packets=acr_packets+1;
        end
        8'h02: begin
          if (packet_header_bch[15:12]!==4'b0000 ||
              packet_header_bch[11:8]===4'b0000)
            $fatal(1,"Audio Sample Packet reserved bits/sample-present mask invalid: %06h",
                   packet_header_bch[23:0]);
          sample_count_in_packet=0;
          for (sub_no=0; sub_no<4; sub_no=sub_no+1) begin
            if (packet_header_bch[8+sub_no]) begin
              sample_count_in_packet=sample_count_in_packet+1;
              if (packet_sub_bch[sub_no][49:48]!==2'b00 ||
                  packet_sub_bch[sub_no][53:52]!==2'b00 ||
                  (^packet_sub_bch[sub_no])!==1'b0)
                $fatal(1,"Audio sample subpacket %0d V/U/reserved/parity invalid",sub_no);
            end
          end
          if (sample_count_in_packet==0)
            $fatal(1,"Audio Sample Packet carries no samples");
          audio_sample_packets=audio_sample_packets+1;
        end
        default:
          $fatal(1,"unexpected HDMI packet type %02h",packet_header_bch[7:0]);
      endcase
    end
  endtask

  initial begin
    legal_video_codebook='0;
    for (integer value=0; value<256; value=value+1)
      for (integer disparity=-16; disparity<=16; disparity=disparity+1)
        legal_video_codebook[model_video_symbol(8'(value),disparity)]=1'b1;
  end

  always @(posedge pixel_clk) begin
    if (!aresetn) begin
      serial_bit_index=0;
      serial_expected_word=30'd0;
      serial_word_valid=1'b0;
      serial_symbols=0;
    end else begin
      phy_was_released=!dut.phy_output_reset;
      serial_expected_word=dut.phy_symbols;
      #1;
      if (phy_was_released && !dut.phy_output_reset && dut.hdmi_mode_active &&
          dut.active_profile_valid && dut.tmds_serializer_aresetn) begin
        serial_word_valid=1'b1;
        serial_bit_index=0;
        check_symbols_serial(0);
        serial_symbols=serial_symbols+1;
      end else begin
        serial_word_valid=1'b0;
      end
    end
  end

  always @(posedge serial_clk or negedge serial_clk) begin
    #1;
    if (!aresetn) begin
      serial_bits=0;
    end else if (serial_word_valid && !dut.phy_output_reset) begin
      if (serial_bit_index<9) begin
        serial_bit_index=serial_bit_index+1;
        serial_bits=serial_bits+1;
      end
      check_symbols_serial(serial_bit_index);
    end
  end

  always @(posedge pixel_clk) begin
    if (!aresetn) protocol_warmup=0;
    else if (!dut.phy_output_reset && protocol_warmup<32)
      protocol_warmup=protocol_warmup+1;
  end

  always @(posedge pixel_clk) begin
    #1;
    if (!aresetn) begin
      data_state=DATA_IDLE; data_preamble_count=0; data_payload_index=0;
      video_state=VIDEO_IDLE; video_preamble_count=0; video_guard_count=0;
      control_run=0; pixel_tick=0; last_ecp_tick=-1; hdmi_active_d1=1'b0;
      packet_header_bch='0;
      for (i=0; i<4; i=i+1) packet_sub_bch[i]='0;
      video_symbols=0; control_symbols=0; data_islands=0;
      avi_packets=0; audio_info_packets=0; audio_sample_packets=0; acr_packets=0;
      vga_remainder=0;
      bch_packets=0; terc4_symbols=0;
      quantizer_checks=0; video_preambles=0; video_guards=0;
      max_control_run=0; ecp_events=0; max_ecp_gap=0;
      ecp_first_gap=0; ecp_tail_gap=0; ecp_min_run=0;
    end else if (!dut.phy_output_reset && protocol_warmup>=32 &&
                 dut.pixel_aresetn && dut.active_profile_valid &&
                 dut.tmds_serializer_aresetn && dut.hdmi_mode_active) begin
      lane0=dut.tmds_lane0; lane1=dut.tmds_lane1; lane2=dut.tmds_lane2;
      if (!hdmi_active_d1) begin
        control_run=0;
        pixel_tick=0;
        last_ecp_tick=-1;
        max_control_run=0;
        ecp_events=0;
        max_ecp_gap=0;
        ecp_first_gap=0;
        ecp_tail_gap=0;
        ecp_min_run=0;
        data_state=DATA_IDLE;
        video_state=VIDEO_IDLE;
      end
      hdmi_active_d1=1'b1;
      pixel_tick=pixel_tick+1;
      if (last_ecp_tick>=0) ecp_tail_gap=pixel_tick-last_ecp_tick;
      if ($isunknown({lane0,lane1,lane2}))
        $fatal(1,"unknown active HDMI TMDS symbol on lane0/1/2: %b/%b/%b",
               lane0,lane1,lane2);
      if (COLOR_MODE==0 && dut.active_profile_valid &&
          dut.active_video_vic===expected_vic(mode_timing_profile)) begin
        if (dut.encoder_pixel_rbg !== expected_rgb(rgb_pipe[10],rgb_vic_pipe[10]))
          $fatal(1,"RGB default quantization mismatch VIC%0d: input=%06h encoded_pixel=%06h expected=%06h",
                 dut.active_video_vic,rgb_pipe[10],dut.encoder_pixel_rbg,
                 expected_rgb(rgb_pipe[10],rgb_vic_pipe[10]));
        quantizer_checks=quantizer_checks+1;
      end

      case (data_state)
        DATA_IDLE: begin
          if (lane1==CONTROL_01 && lane2==CONTROL_01) begin
            if (!dut.hdmi_mode_active || video_state!=VIDEO_IDLE || !is_control_symbol(lane0))
              $fatal(1,"data preamble observed while HDMI inactive or video framing active");
            data_state=DATA_PREAMBLE;
            data_preamble_count=1;
            control_run=0;
          end else begin
            case (video_state)
              VIDEO_PRE: begin
                if (lane1!==CONTROL_01 || lane2!==CONTROL_00 || video_preamble_count>=8)
                  $fatal(1,"video preamble symbol/length invalid at count=%0d",video_preamble_count);
                if (!legal_video_codebook[lane0] && !is_control_symbol(lane0))
                  $fatal(1,"video preamble lane0 is not a TMDS/control symbol: %03h",lane0);
                if (lane0 !== control_symbol_for_sync({
                      dut.u_hdmi_mode_mux.vsync_pipe[2],
                      dut.u_hdmi_mode_mux.hsync_pipe[2]}))
                  $fatal(1,"video preamble lost HSYNC/VSYNC at symbol %0d",video_preamble_count);
                video_preamble_count=video_preamble_count+1;
                control_run=0;
                if (video_preamble_count==8) begin
                  video_state=VIDEO_GUARD;
                  video_guard_count=0;
                end
              end
              VIDEO_GUARD: begin
                if (lane0!==VIDEO_GUARD_L0_L2 || lane1!==VIDEO_GUARD_L1 ||
                    lane2!==VIDEO_GUARD_L0_L2)
                  $fatal(1,"video guard-band symbol mismatch: %03h/%03h/%03h",lane0,lane1,lane2);
                video_guard_count=video_guard_count+1;
                control_run=0;
                if (video_guard_count==2) begin
                  video_state=VIDEO_IDLE;
                  video_guards=video_guards+1;
                end
              end
              default: begin
                if (lane1==CONTROL_01 && lane2==CONTROL_00) begin
                  if (!dut.hdmi_mode_active)
                    $fatal(1,"video preamble appeared while DVI mode is active");
                  video_state=VIDEO_PRE;
                  video_preamble_count=1;
                  video_preambles=video_preambles+1;
                  control_run=0;
                end else if (lane0===VIDEO_GUARD_L0_L2 && lane1===VIDEO_GUARD_L1 &&
                             lane2===VIDEO_GUARD_L0_L2) begin
                  $fatal(1,"video guard-band appeared without an 8-symbol preamble");
                end else if (is_control_symbol(lane0) && is_control_symbol(lane1) &&
                             is_control_symbol(lane2)) begin
                  if (dut.hdmi_mode_active &&
                      lane0 !== control_symbol_for_sync({
                        dut.u_hdmi_mode_mux.vsync_pipe[2],
                        dut.u_hdmi_mode_mux.hsync_pipe[2]}))
                    $fatal(1,"control period lost HSYNC/VSYNC: lane0=%03h",lane0);
                  control_symbols=control_symbols+1;
                  if (lane1==CONTROL_00 && lane2==CONTROL_00) begin
                    control_run=control_run+1;
                    if (dut.hdmi_mode_active) begin
                      if (control_run>max_control_run) max_control_run=control_run;
                      if (control_run>=32) begin
                        if (ecp_min_run==0 || control_run<ecp_min_run)
                          ecp_min_run=control_run;
                        if (control_run==32) begin
                          if (ecp_events==0) ecp_first_gap=pixel_tick;
                          if (last_ecp_tick>=0) begin
                            interval=pixel_tick-last_ecp_tick;
                            if (interval>max_ecp_gap) max_ecp_gap=interval;
                          end
                          last_ecp_tick=pixel_tick;
                          ecp_tail_gap=0;
                          ecp_events=ecp_events+1;
                        end
                      end
                    end
                  end else begin
                    control_run=0;
                  end
                  if (!dut.hdmi_mode_active)
                    dvi_control_symbols=dvi_control_symbols+1;
                end else begin
                  control_run=0;
                  if (!legal_video_codebook[lane0] ||
                      !legal_video_codebook[lane1] ||
                      !legal_video_codebook[lane2])
                    $fatal(1,"illegal video/control symbol triplet %03h/%03h/%03h",
                           lane0,lane1,lane2);
                  video_symbols=video_symbols+1;
                  if (!dut.hdmi_mode_active)
                    dvi_video_symbols=dvi_video_symbols+1;
                end
              end
            endcase
          end
        end
        DATA_PREAMBLE: begin
          if (data_preamble_count>=8 || lane1!==CONTROL_01 || lane2!==CONTROL_01 ||
              !is_control_symbol(lane0))
            $fatal(1,"data preamble symbol/length invalid at count=%0d",data_preamble_count);
          if (lane0 !== control_symbol_for_sync({
                dut.u_hdmi_mode_mux.vsync_pipe[2],
                dut.u_hdmi_mode_mux.hsync_pipe[2]}))
            $fatal(1,"data preamble lost HSYNC/VSYNC at symbol %0d",data_preamble_count);
          data_preamble_count=data_preamble_count+1;
          if (data_preamble_count==8) data_state=DATA_GUARD_A;
          control_run=0;
        end
        DATA_GUARD_A,DATA_GUARD_B,DATA_TRAIL_A,DATA_TRAIL_B: begin
          if (lane1!==DATA_GUARD_L1_L2 || lane2!==DATA_GUARD_L1_L2 ||
              !decode_terc4(lane0,terc0) || terc0[3:2]!==2'b11 ||
              terc0[1:0] !== {dut.u_hdmi_mode_mux.vsync_pipe[2],
                              dut.u_hdmi_mode_mux.hsync_pipe[2]})
            $fatal(1,"data guard-band symbol mismatch/state=%0d: %03h/%03h/%03h",
                   data_state,lane0,lane1,lane2);
          terc4_symbols=terc4_symbols+1;
          case (data_state)
            DATA_GUARD_A: data_state=DATA_GUARD_B;
            DATA_GUARD_B: begin
              data_state=DATA_PAYLOAD;
              data_payload_index=0;
              packet_header_bch='0;
              for (i=0; i<4; i=i+1) packet_sub_bch[i]='0;
            end
            DATA_TRAIL_A: data_state=DATA_TRAIL_B;
            DATA_TRAIL_B: begin
              data_state=DATA_IDLE;
              data_islands=data_islands+1;
            end
          endcase
          control_run=0;
        end
        DATA_PAYLOAD: begin
          if (!decode_terc4(lane0,terc0) || !decode_terc4(lane1,terc1) ||
              !decode_terc4(lane2,terc2))
            $fatal(1,"illegal TERC4 symbol in data payload profile=%0d VIC=%0d x=%0d phase=%0d second=%0d mode=%0d state=%0d index=%0d sync=%b%b symbols=%03h/%03h/%03h",
                   mode_timing_profile,dut.active_video_vic,
                   dut.u_line_slot_scheduler.x_count,
                   dut.u_line_slot_scheduler.phase_count,
                   dut.u_line_slot_scheduler.second_island_start_count,
                   dut.u_hdmi_mode_mux.mode_pipe[2],data_state,data_payload_index,
                   dut.u_hdmi_mode_mux.vsync_pipe[2],
                   dut.u_hdmi_mode_mux.hsync_pipe[2],lane0,lane1,lane2);
          terc4_symbols=terc4_symbols+3;
          if (terc0[3] !== ((data_payload_index==0)?1'b0:1'b1))
            $fatal(1,"data-island header first-character/reserved D3 bit mismatch at %0d",
                   data_payload_index);
          if (terc0[1:0] !== {dut.u_hdmi_mode_mux.vsync_pipe[2],
                              dut.u_hdmi_mode_mux.hsync_pipe[2]})
            $fatal(1,"data-island payload lost HSYNC/VSYNC at index %0d",
                   data_payload_index);
          packet_header_bch[data_payload_index]=terc0[2];
          for (slot=0; slot<4; slot=slot+1) begin
            packet_sub_bch[slot][2*data_payload_index]=terc1[slot];
            packet_sub_bch[slot][2*data_payload_index+1]=terc2[slot];
          end
          if (data_payload_index==31) begin
            validate_decoded_packet();
            data_state=DATA_TRAIL_A;
          end else begin
            data_payload_index=data_payload_index+1;
          end
          control_run=0;
        end
        default:
          $fatal(1,"invalid data monitor state %0d",data_state);
      endcase

      if (phy_errors!==2'b00)
        $fatal(1,"TX PHY error status is nonzero: %b",phy_errors);
    end
  end

  always @(posedge pixel_clk) begin
    #1;
    if (!aresetn) begin
      dvi_video_symbols=0;
      dvi_control_symbols=0;
      dvi_errors=0;
    end else if (dut.pixel_aresetn && dut.active_profile_valid &&
                 dut.tmds_serializer_aresetn && !dut.phy_output_reset &&
                 !dut.hdmi_mode_active && protocol_warmup>=32) begin
      lane0=dut.tmds_lane0; lane1=dut.tmds_lane1; lane2=dut.tmds_lane2;
      if (!$isunknown({lane0,lane1,lane2})) begin
        // The preamble control-pair signatures are unique. Guard and TERC4
        // values alone can overlap legal active-video TMDS codewords, so DVI
        // leak detection does not infer an island from those values alone.
        if (lane1==CONTROL_01 && (lane2==CONTROL_01 || lane2==CONTROL_00)) begin
          dvi_errors=dvi_errors+1;
        end else if (is_control_symbol(lane0) && is_control_symbol(lane1) &&
                     is_control_symbol(lane2)) begin
          if (lane1==CONTROL_00 && lane2==CONTROL_00)
            dvi_control_symbols=dvi_control_symbols+1;
          else
            dvi_errors=dvi_errors+1;
        end else if (legal_video_codebook[lane0] &&
                     legal_video_codebook[lane1] &&
                     legal_video_codebook[lane2]) begin
          dvi_video_symbols=dvi_video_symbols+1;
        end else begin
          dvi_errors=dvi_errors+1;
        end
      end
    end
  end

endmodule
