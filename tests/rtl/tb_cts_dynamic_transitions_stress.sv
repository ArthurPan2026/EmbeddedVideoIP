`timescale 1ns/1ps
module tb_cts_dynamic_transitions_stress;
  localparam logic [2:0] ST_WAIT_FRAME = 3'd3, ST_WAIT_LOCK = 3'd4,
                         ST_WAIT_CONFIG = 3'd5, ST_FAILED = 3'd7;
  localparam int ACTIVE_LINES = 16, FRAME_LINES = 22;
  localparam int LOCK_TIMEOUT = 5000;
  logic ctrl_clk = 0, ref_clk = 0, resetn = 0;
  logic clock_resetn = 0;
  logic commit = 0, error_clear = 0, config_ready = 1;
  logic [3:0] request = 0;
  logic request_hdmi = 1;
  wire [1:0] clock_mode;
  wire [3:0] timing_profile, active_mode;
  wire [2:0] state, failure_stage;
  wire busy, error, reset_hold, force_dvi, audio_allow;
  wire pixel_clk, serial_clk, serdes_pixel_clk, clock_locked;
  logic pixel_reset_request = 0, raw_vsync = 0;
  logic tx_hdmi = 0, tx_audio = 0;
  wire pixel_resetn, de, hs, vs;
  wire clk_p, clk_n;
  wire [2:0] data_p, data_n;
  logic sample_clk = 0, observe = 0;
  wire rx_locked;
  wire [31:0] rx_errors, control_symbols, video_symbols, video_periods;
  wire [31:0] islands, packets, avi, audio_info, audio_sample, acr;
  wire [7:0] last_vic;
  int serial_edges = 0;
  int pcm_ticks = 0;
  logic pcm_valid = 0;
  wire pcm_ready;
  logic [47:0] pcm_data = 48'h123456_abcdef;
  int completed_changes = 0;

  always #5 ctrl_clk = ~ctrl_clk;
  always #10 ref_clk = ~ref_clk;

  evip_tx_clocks clocks (
    .ctrl_clk(ctrl_clk), .resetn(clock_resetn), .ref_clk(ref_clk), .mode(clock_mode),
    .pixel_clk(pixel_clk), .serial_clk(serial_clk), .serdes_pixel_clk(serdes_pixel_clk),
    .serial_monitor_clk(), .locked(clock_locked)
  );
  hdmi_mode_transition_ctrl #(
    .ENABLE_1080P60(1), .LOCK_STABLE_CYCLES(8), .LOCK_TIMEOUT_CYCLES(LOCK_TIMEOUT),
    .VSYNC_TIMEOUT_CYCLES(100000), .CONFIG_TIMEOUT_CYCLES(5000)
  ) transition_ctrl (
    .clk(ctrl_clk), .aresetn(resetn), .mode_commit(commit), .mode_req(request),
    .mode_error_clear(error_clear), .mode_config_ready(config_ready),
    .pixel_vsync_async(raw_vsync), .clock_locked({2{clock_locked}}),
    .clock_mode(clock_mode), .clock_profile_sel(), .timing_profile(timing_profile),
    .mode_busy(busy), .mode_active(active_mode), .mode_error(error),
    .pixel_reset_hold(reset_hold), .force_dvi_safe(force_dvi), .audio_allow(audio_allow),
    .debug_state(state), .failure_stage(failure_stage), .debug_vsync_level()
  );

  // 复用输出包装器的复位与 VSYNC 跨域路径，以及顶层的 HDMI、音频门控。
  always @(posedge ctrl_clk or negedge resetn) begin
    if (!resetn) begin
      pixel_reset_request <= 0;
      tx_hdmi <= 0;
      tx_audio <= 0;
    end else begin
      pixel_reset_request <= !reset_hold && clock_locked;
      tx_hdmi <= request_hdmi && !force_dvi;
      tx_audio <= audio_allow && !force_dvi;
    end
  end
  embedded_video_ip_reset_sync pixel_reset (
    .clk(pixel_clk), .async_aresetn(pixel_reset_request), .sync_aresetn(pixel_resetn)
  );
  always @(posedge pixel_clk or negedge pixel_resetn)
    if (!pixel_resetn) raw_vsync <= 0;
    else raw_vsync <= vs;

  // 水平尺寸、同步极性与四档像素时钟均沿用产品值。缩短垂直帧供切换压力测试。
  evip_modes::raster_t geom;
  assign geom = evip_modes::timing(timing_profile);
  int unsigned x=0, y=0;
  always @(posedge pixel_clk or negedge pixel_resetn) begin
    if(!pixel_resetn) begin x<=0; y<=0; end
    else if(x==geom.ht-1) begin x<=0; y<=y==FRAME_LINES-1?0:y+1; end
    else x<=x+1;
  end
  assign de = pixel_resetn && x<geom.width && y<ACTIVE_LINES;
  assign hs = (x>=geom.hs && x<geom.he) == geom.positive;
  assign vs = (y>=ACTIVE_LINES+1 && y<ACTIVE_LINES+3) == geom.positive;
  // 100 MHz PCM 域约每 2083/2084 拍发一个 48 kHz 样本，遵守 FIFO 背压。
  always @(posedge ctrl_clk) begin
    if (!resetn || !tx_audio) begin
      pcm_ticks <= 0;
      pcm_valid <= 0;
    end else begin
      if (pcm_valid && pcm_ready) begin
        pcm_valid <= 0;
        pcm_data <= pcm_data + 48'h000001_000001;
      end
      if (pcm_ticks >= 100000000 - 48000 && (!pcm_valid || pcm_ready)) begin
        pcm_ticks <= pcm_ticks + 48000 - 100000000;
        pcm_valid <= 1;
      end else if (pcm_ticks < 100000000 - 48000) begin
        pcm_ticks <= pcm_ticks + 48000;
      end
    end
  end
  embedded_video_ip_7series_tx #(.USE_RUNTIME_VIDEO_PROFILE(1)) tx (
    .pixel_clk(pixel_clk), .serial_clk(serial_clk), .serdes_pixel_clk(serdes_pixel_clk),
    .audio_pcm_clk(ctrl_clk), .aresetn(pixel_resetn), .hdmi_mode_request(tx_hdmi),
    .output_color_ycbcr(1'b0), .video_rgb(24'h235a97), .video_de(de), .hsync(hs), .vsync(vs),
    .mode_timing_profile(timing_profile), .audio_pcm_tdata(pcm_data), .audio_pcm_tvalid(pcm_valid),
    .audio_pcm_tready(pcm_ready), .hdmi_audio_enable(tx_audio), .audio_mute(!tx_audio),
    .audio_gain_q15(17'd32768), .tmds_tx_clk_p(clk_p), .tmds_tx_clk_n(clk_n),
    .tmds_tx_data_p(data_p), .tmds_tx_data_n(data_n),
    .audio_underflow_event(), .audio_overflow_event(), .phy_errors()
  );

  // 每个串行 DDR 边沿后采样一次。模拟 SERDES 模型需要避开同一时刻的时钟事件。
  always @(posedge serial_clk or negedge serial_clk) begin
    #100ps;
    serial_edges++;
    sample_clk = 1;
    #100ps;
    sample_clk = 0;
  end
  hdmi_14b_cts_scoreboard rx (
    .resetn(observe), .serial_sample_clk(sample_clk), .tmds_clk_p(clk_p), .tmds_clk_n(clk_n),
    .tmds_data_p(data_p), .tmds_data_n(data_n), .locked(rx_locked), .errors(rx_errors),
    .control_symbols(control_symbols), .video_symbols(video_symbols), .video_periods(video_periods),
    .data_islands(islands), .packet_count(packets), .avi_packets(avi), .last_avi_vic(last_vic),
    .audio_info_packets(audio_info), .audio_sample_packets(audio_sample), .acr_packets(acr)
  );

  // 任何已纳入检查的窗口都须保有串行采样，即使记录窗口从未收到合法符号。
  int serial_edges_prev = 0;
  always @(negedge ctrl_clk) begin
    if (observe && serial_edges == serial_edges_prev)
      $fatal(1, "有效检查窗口意外失去串行边沿，档位=%0d", active_mode);
    serial_edges_prev = serial_edges;
  end

  function automatic int horizontal_total(input logic [1:0] profile);
    case (profile)
      0: return 800;
      1: return 1650;
      default: return 2200;
    endcase
  endfunction

  task automatic check_window(input string label, input bit hdmi, input logic [7:0] vic,
                              input logic [1:0] profile);
    realtime t0, period, expected;
    begin
      $display("ENTER %s %t",label,$time);
      for(int i=0;i<10000 && !(pixel_resetn && !tx.phy_output_reset && tx.hdmi_mode_active === hdmi);i++)
        @(negedge pixel_clk);
      if({pixel_resetn,tx.phy_output_reset,tx.hdmi_mode_active} !== {2'b10,hdmi})
        $fatal(1,"%s resetn=%b phy_reset=%b request=%b active=%b xy=%d,%d",label,pixel_resetn,tx.phy_output_reset,tx_hdmi,tx.hdmi_mode_active,x,y);
      @(negedge pixel_clk);
      t0 = $realtime;
      @(negedge pixel_clk);
      period = $realtime - t0;
      case (profile)
        0: expected = 39.72;
        3: expected = 6.734;
        default: expected = 13.468;
      endcase
      if (period < expected - 0.10 || period > expected + 0.10)
        $fatal(1, "%s 像素时钟错误，实测=%0.4f ns，期望=%0.4f ns", label, period, expected);
      observe = 1;
      repeat (3 * FRAME_LINES * horizontal_total(profile)) @(negedge pixel_clk);
      if (!rx_locked || rx_errors != 0 || control_symbols == 0 || video_symbols == 0)
        $fatal(1, "%s 串行解码失败 lock=%b errors=%0d control=%0d video=%0d", label,
               rx_locked, rx_errors, control_symbols, video_symbols);
      if (hdmi && (video_periods == 0 || islands == 0 || packets == 0 ||
                   avi == 0 || last_vic !== vic || audio_info == 0 || audio_sample == 0 || acr == 0))
        $fatal(1, "%s HDMI 计数错误 video=%0d islands=%0d packets=%0d AVI=%0d/VIC%0d audio=%0d/%0d/%0d",
               label, video_periods, islands, packets, avi, last_vic, audio_info, audio_sample, acr);
      if (!hdmi && (video_periods != 0 || islands != 0 || packets != 0))
        $fatal(1, "%s DVI 窗口混入 HDMI 帧结构 video=%0d islands=%0d packets=%0d",
               label, video_periods, islands, packets);
      $display("CTS_DYNAMIC_WINDOW %s profile=%0d t_pixel=%0.4f ns lock=%b errors=%0d control=%0d video=%0d/%0d islands=%0d packets=%0d AVI=%0d/VIC%0d audio=%0d/%0d/%0d",
               label, profile, period, rx_locked, rx_errors, control_symbols, video_symbols,
               video_periods, islands, packets, avi, last_vic, audio_info, audio_sample, acr);
      observe = 0;
    end
  endtask

  task automatic send_commit(input logic [1:0] profile, input bit clear_error);
    @(negedge ctrl_clk);
    request = profile;
    error_clear = clear_error;
    commit = 1;
    @(negedge ctrl_clk);
    commit = 0;
    error_clear = 0;
  endtask

  task automatic change_profile(input logic [1:0] old_profile, new_profile);
    config_ready = 0;
    send_commit(new_profile, 0);
    if (state !== ST_WAIT_FRAME || active_mode !== old_profile || timing_profile !== old_profile ||
        clock_mode !== evip_modes::clock_for(old_profile) || reset_hold || !busy)
      $fatal(1, "模式切换未等待原档位帧边界 %0d -> %0d", old_profile, new_profile);
    wait (state == ST_WAIT_LOCK);
    @(negedge ctrl_clk);
    if (clock_mode !== evip_modes::clock_for(new_profile) || timing_profile !== old_profile || active_mode !== old_profile ||
        !reset_hold || !force_dvi || audio_allow)
      $fatal(1, "切换时钟期间未保持安全态 %0d -> %0d", old_profile, new_profile);
    wait (state == ST_WAIT_CONFIG);
    repeat (8) @(negedge ctrl_clk);
    if (!clock_locked || active_mode !== old_profile || timing_profile !== new_profile ||
        !reset_hold || !force_dvi || tx_hdmi || tx_audio || pixel_resetn)
      $fatal(1, "等待配置期间提前启用新档位 %0d -> %0d", old_profile, new_profile);
    config_ready = 1;
    wait (!busy);
    @(negedge ctrl_clk);
    if (error || active_mode !== new_profile || force_dvi || !audio_allow)
      $fatal(1, "新档位未完成 %0d -> %0d", old_profile, new_profile);
    completed_changes++;
  endtask

  task automatic inject_lock_timeout;
    int edges_at_stop;
    send_commit(2'd1, 0);
    wait (state == ST_WAIT_LOCK);
    @(negedge ctrl_clk);
    clock_resetn = 0;
    repeat (30) @(negedge ctrl_clk);
    edges_at_stop = serial_edges;
    wait (state == ST_FAILED);
    repeat (8) @(negedge ctrl_clk);
    if (!error || failure_stage !== ST_WAIT_LOCK || busy || active_mode !== 2'd0 ||
        !reset_hold || !force_dvi || audio_allow || tx_audio || tx_hdmi || pixel_resetn ||
        clock_locked || serial_edges != edges_at_stop || clk_p !== 1'b0 || data_p !== 3'b000)
      $fatal(1, "故意停钟未触发静默锁超时 state=%0d failure=%0d lock=%b errors=%b edges=%0d",
             state, failure_stage, clock_locked, error, serial_edges - edges_at_stop);
    $display("CTS_DYNAMIC_INTENTIONAL_STOP failure=WAIT_LOCK serial_edges=%0d active=%0d",
             serial_edges - edges_at_stop, active_mode);
    clock_resetn = 1;
    send_commit(2'd1, 1);
    wait (!busy);
    @(negedge ctrl_clk);
    if (error || active_mode !== 2'd1 || !clock_locked || force_dvi || !audio_allow)
      $fatal(1, "锁超时后重新提交失败");
  endtask

  initial begin
    repeat (8) @(negedge ctrl_clk);
    resetn = 1;
    clock_resetn = 1;
    wait (!busy);
    if (error || active_mode !== 2'd0) $fatal(1, "VIC1 启动失败");
    check_window("boot 480p60 HDMI", 1, 8'd1, 2'd0);

    change_profile(2'd0, 2'd1);
    check_window("720p60 HDMI", 1, 8'd4, 2'd1);
    @(negedge ctrl_clk);
    request_hdmi = 0;
    check_window("720p60 DVI", 0, 8'd4, 2'd1);
    @(negedge ctrl_clk);
    request_hdmi = 1;
    check_window("720p60 HDMI after DVI", 1, 8'd4, 2'd1);

    change_profile(2'd1, 2'd2);
    check_window("1080p30 HDMI", 1, 8'd34, 2'd2);
    change_profile(2'd2, 2'd3);
    check_window("1080p60 HDMI", 1, 8'd16, 2'd3);
    change_profile(2'd3, 2'd0);
    check_window("return 480p60 HDMI", 1, 8'd1, 2'd0);

    inject_lock_timeout();
    check_window("recovered 720p60 HDMI", 1, 8'd4, 2'd1);
    if (completed_changes != 4) $fatal(1, "未覆盖全部四个模式切换");
    $display("TEST_PASS: cts_dynamic_transitions_stress changes=%0d HDMI/DVI lock_timeout_retry=1",
             completed_changes);
    $finish;
  end

  initial begin
    // Accelerated geometry bounds all eight measurement windows to < 20 ms.
    #20ms;
    $fatal(1, "动态切换看门狗超时 state=%0d failure=%0d profile=%0d lock=%b error=%b rx_errors=%0d",
           state, failure_stage, active_mode, clock_locked, error, rx_errors);
  end
endmodule
