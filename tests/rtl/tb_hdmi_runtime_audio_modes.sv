`timescale 1ns/1ps
module tb_hdmi_runtime_audio_modes;
  localparam logic [2:0] MODE_CONTROL = 3'd0;
  localparam logic [2:0] MODE_DATA_PREAMBLE = 3'd3;
  localparam logic [2:0] MODE_DATA_GUARD = 3'd5;
  localparam logic [2:0] MODE_DATA_PAYLOAD = 3'd6;
  localparam integer VIDEO_LOOKAHEAD_CYCLES = 10;
  localparam integer LINES_PER_MODE = 120;

  logic pixel_clk = 1'b0;
  logic audio_pcm_clk = 1'b0;
  logic resetn = 1'b0;
  logic [1:0] mode_profile = 2'd0;
  logic hdmi_mode_request = 1'b1;
  logic hdmi_audio_enable = 1'b0;
  logic [47:0] audio_pcm_tdata = 48'd0;
  logic audio_pcm_tvalid = 1'b0;
  logic audio_pcm_tready;
  logic [31:0] raster_x = 0;
  logic [31:0] raster_y = 0;
  logic [1:0] raster_profile_q = 0;
  logic [9:0] de_history = 10'd0;
  logic [9:0] hsync_history = 10'h3ff;
  logic [31:0] pixel_clock_hz;
  logic [31:0] h_total, h_active_size, h_sync_start, h_sync_width;
  logic [31:0] v_total, v_active_size, v_sync_start, v_sync_width;
  logic hsync_active_level, vsync_active_level;
  logic hsync_active, vsync_active;
  logic video_de, hsync, vsync;
  logic hdmi_mode_active;
  logic line_prepare, second_slot_window, packet_start;
  logic [2:0] symbol_mode;
  logic packet_valid, packet_ready, packet_cancel, packet_cancel_link;
  logic packet_cancel_sched, packet_cancel_assembler, packet_cancel_link_assembler;
  logic packet_loaded, packet_loaded_avi, packet_active, packet_done;
  logic packet_island_committed;
  logic [23:0] packet_header;
  logic [55:0] packet_sub0, packet_sub1, packet_sub2, packet_sub3;
  logic [8:0] packet_data;
  logic audio_underflow_event, audio_overflow_event;
  integer packet_count [0:3];
  integer acr_count [0:3];
  integer infoframe_count [0:3];
  integer underflow_count [0:3];
  integer completion_count [0:3];
  integer line_prepare_count [0:3];
  integer sample_sequence = 1;
  localparam integer AUDIO_PCM_CLK_HZ = 200_000_000;
  localparam integer AUDIO_SAMPLE_RATE_HZ = 48_000;
  logic [31:0] audio_sample_phase = 32'd0;
  integer mode_index;
  integer wait_count;
  integer line_count;

  always begin
    #(500_000_000.0 / profile_pclk(mode_profile));
    pixel_clk = ~pixel_clk;
  end
  always #2.5 audio_pcm_clk = ~audio_pcm_clk;

  function automatic logic [7:0] profile_vic(input logic [1:0] profile);
    case (profile)
      2'd0: profile_vic = 8'd1;
      2'd1: profile_vic = 8'd4;
      2'd2: profile_vic = 8'd34;
      default: profile_vic = 8'd16;
    endcase
  endfunction

  function automatic logic [31:0] profile_pclk(input logic [1:0] profile);
    case (profile)
      2'd0: profile_pclk = 32'd25_178_571;
      2'd1: profile_pclk = 32'd74_250_000;
      2'd2: profile_pclk = 32'd74_250_000;
      default: profile_pclk = 32'd148_500_000;
    endcase
  endfunction

  function automatic logic [31:0] profile_htotal(input logic [1:0] profile);
    case (profile)
      2'd0: profile_htotal = 32'd800;
      2'd1: profile_htotal = 32'd1650;
      default: profile_htotal = 32'd2200;
    endcase
  endfunction

  function automatic logic [31:0] profile_hactive(input logic [1:0] profile);
    case (profile)
      2'd0: profile_hactive = 32'd640;
      2'd1: profile_hactive = 32'd1280;
      default: profile_hactive = 32'd1920;
    endcase
  endfunction

  function automatic logic [31:0] profile_hsync_start(input logic [1:0] profile);
    case (profile)
      2'd0: profile_hsync_start = 32'd656;
      2'd1: profile_hsync_start = 32'd1390;
      2'd2: profile_hsync_start = 32'd2008;
      default: profile_hsync_start = 32'd2008;
    endcase
  endfunction

  function automatic logic [31:0] profile_hsync_width(input logic [1:0] profile);
    case (profile)
      2'd0: profile_hsync_width = 32'd96;
      2'd1: profile_hsync_width = 32'd40;
      default: profile_hsync_width = 32'd44;
    endcase
  endfunction

  function automatic logic [31:0] profile_vtotal(input logic [1:0] profile);
    case (profile)
      2'd0: profile_vtotal = 32'd525;
      2'd1: profile_vtotal = 32'd750;
      default: profile_vtotal = 32'd1125;
    endcase
  endfunction

  function automatic logic [31:0] profile_vactive(input logic [1:0] profile);
    case (profile)
      2'd0: profile_vactive = 32'd480;
      2'd1: profile_vactive = 32'd720;
      default: profile_vactive = 32'd1080;
    endcase
  endfunction

  function automatic logic [31:0] profile_vsync_start(input logic [1:0] profile);
    case (profile)
      2'd0: profile_vsync_start = 32'd490;
      2'd1: profile_vsync_start = 32'd725;
      2'd2: profile_vsync_start = 32'd1084;
      default: profile_vsync_start = 32'd1084;
    endcase
  endfunction

  function automatic logic [31:0] profile_vsync_width(input logic [1:0] profile);
    case (profile)
      2'd0: profile_vsync_width = 32'd2;
      2'd1: profile_vsync_width = 32'd5;
      default: profile_vsync_width = 32'd5;
    endcase
  endfunction

  always_comb begin
    pixel_clock_hz = profile_pclk(mode_profile);
    h_total = profile_htotal(mode_profile);
    h_active_size = profile_hactive(mode_profile);
    h_sync_start = profile_hsync_start(mode_profile);
    h_sync_width = profile_hsync_width(mode_profile);
    v_total = profile_vtotal(mode_profile);
    v_active_size = profile_vactive(mode_profile);
    v_sync_start = profile_vsync_start(mode_profile);
    v_sync_width = profile_vsync_width(mode_profile);
    hsync_active_level = (mode_profile == 2'd0) ? 1'b0 : 1'b1;
    vsync_active_level = (mode_profile == 2'd0) ? 1'b0 : 1'b1;
    hsync_active = (raster_x >= h_sync_start) && (raster_x < h_sync_start + h_sync_width);
    vsync_active = (raster_y >= v_sync_start) && (raster_y < v_sync_start + v_sync_width);
    hsync = hsync_active_level ? hsync_active : !hsync_active;
    vsync = vsync_active_level ? vsync_active : !vsync_active;
    video_de = (raster_x < h_active_size) && (raster_y < v_active_size);
  end

  always_ff @(posedge pixel_clk or negedge resetn) begin
    if (!resetn) begin
      raster_x <= 0;
      raster_y <= 0;
      raster_profile_q <= 2'd0;
      de_history <= 10'd0;
      hsync_history <= 10'h3ff;
    end else if (mode_profile != raster_profile_q) begin
      raster_x <= 0;
      raster_y <= 0;
      raster_profile_q <= mode_profile;
      de_history <= 10'd0;
      hsync_history <= {10{!hsync_active_level}};
    end else begin
      de_history <= {de_history[8:0], video_de};
      hsync_history <= {hsync_history[8:0], hsync};
      if (raster_x + 1 >= h_total) begin
        raster_x <= 0;
        raster_y <= (raster_y + 1 >= v_total) ? 0 : raster_y + 1'b1;
      end else begin
        raster_x <= raster_x + 1'b1;
      end
    end
  end

  always_ff @(posedge audio_pcm_clk or negedge resetn) begin
    if (!resetn) begin
      audio_pcm_tvalid <= 1'b0;
      audio_pcm_tdata <= 48'd0;
      sample_sequence <= 1;
      audio_sample_phase <= 32'd0;
    end else if (audio_pcm_tvalid && !audio_pcm_tready) begin
      // Hold a scheduled AXIS sample stable until the receiver accepts it.
    end else if (audio_sample_phase + AUDIO_SAMPLE_RATE_HZ >= AUDIO_PCM_CLK_HZ) begin
      audio_sample_phase <= audio_sample_phase + AUDIO_SAMPLE_RATE_HZ - AUDIO_PCM_CLK_HZ;
      // The input clock is 200 MHz; the accumulator emits a new stereo frame at 48 kHz.
      audio_pcm_tvalid <= 1'b1;
      audio_pcm_tdata <= {24'(sample_sequence * -7919), 24'(sample_sequence * 3571)};
      sample_sequence <= sample_sequence + 1;
    end else begin
      audio_sample_phase <= audio_sample_phase + AUDIO_SAMPLE_RATE_HZ;
      audio_pcm_tvalid <= 1'b0;
    end
  end

  hdmi_pcm_packet_source #(
    .ENABLE_HDMI_AUDIO(1'b1), .AUDIO_SAMPLE_RATE_HZ(48_000),
    .USE_VIDEO_PROFILE_CLOCKS(1'b1), .FIFO_ADDR_WIDTH(4)
  ) audio_source (
    .pixel_clk(pixel_clk), .audio_pcm_clk(audio_pcm_clk),
    .pixel_clock_hz(pixel_clock_hz), .h_total(h_total), .video_vic(profile_vic(mode_profile)),
    .pixel_aresetn(resetn), .audio_pcm_aresetn(resetn),
    .hdmi_mode_active(hdmi_mode_active), .vsync(vsync),
    .line_prepare(line_prepare), .second_slot_window(second_slot_window),
    .packet_island_committed(packet_island_committed),
    .packet_active(packet_active),
    .audio_pcm_tdata(audio_pcm_tdata), .audio_pcm_tvalid(audio_pcm_tvalid),
    .audio_pcm_tready(audio_pcm_tready), .hdmi_audio_enable(hdmi_audio_enable),
    .audio_mute(1'b0), .audio_gain_q15(17'd32768),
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

  hdmi_line_slot_scheduler #(.VIDEO_LOOKAHEAD_CYCLES(VIDEO_LOOKAHEAD_CYCLES), .H_COUNT_WIDTH(12)) slot_scheduler (
    .pixel_clk(pixel_clk), .aresetn(resetn),
    .h_total(h_total[11:0]), .h_active_size(h_active_size[11:0]),
    .h_sync_start(h_sync_start[11:0]), .hsync_active_level(hsync_active_level),
    .hdmi_mode_request(hdmi_mode_request), .video_profile_valid(1'b1),
    .hdmi_mode_active(hdmi_mode_active), .packet_active(packet_active),
    .video_de_lookahead(video_de), .video_de_delayed(de_history[9]),
    .hsync_delayed(hsync_history[9]), .packet_loaded(packet_loaded),
    .packet_offer(packet_valid), .packet_cancel(packet_cancel_sched),
    .line_prepare(line_prepare),
    .packet_prepare_second_window(second_slot_window),
    .packet_island_committed(packet_island_committed),
    .symbol_mode(symbol_mode), .packet_start(packet_start)
  );

  always @(posedge pixel_clk) begin
    if (resetn) begin
      if (line_prepare)
        line_prepare_count[mode_profile] = line_prepare_count[mode_profile] + 1;
      if (packet_start) begin
        if (!packet_loaded)
          $fatal(1, "packet_start asserted without a loaded packet");
        case (packet_assembler.active_header[7:0])
          8'h01: acr_count[mode_profile] = acr_count[mode_profile] + 1;
          8'h02: begin
            packet_count[mode_profile] = packet_count[mode_profile] + 1;
            if (packet_assembler.active_sub[0] === 56'd0)
              $fatal(1, "audio packet contains no PCM data in profile %0d", mode_profile);
          end
          8'h84: begin
            infoframe_count[mode_profile] = infoframe_count[mode_profile] + 1;
            if (packet_assembler.active_sub[0][23:16] !== 8'h00)
              $fatal(1, "LPCM Audio InfoFrame SF/SS must be zero in profile %0d", mode_profile);
          end
        endcase
      end
      if (audio_underflow_event)
        underflow_count[mode_profile] = underflow_count[mode_profile] + 1;
      if (packet_done)
        completion_count[mode_profile] = completion_count[mode_profile] + 1;
      if (packet_active && symbol_mode == MODE_DATA_PAYLOAD && $isunknown(packet_data))
        $fatal(1, "unknown TMDS packet payload in profile %0d", mode_profile);
    end
  end


  integer island_phase;
  always @(negedge pixel_clk) begin
    if (resetn && slot_scheduler.phase_active && slot_scheduler.timing_locked &&
        !slot_scheduler.profile_geometry_changed && raster_x >= h_sync_start &&
        raster_x < h_total) begin
      if (slot_scheduler.phase_count >= 9'd44 &&
          slot_scheduler.phase_count < slot_scheduler.second_island_start_count &&
          symbol_mode !== MODE_CONTROL)
        $fatal(1,"island gap lost Control: profile=%0d x=%0d phase=%0d mode=%0d",
               mode_profile, raster_x, slot_scheduler.phase_count, symbol_mode);
      if (slot_scheduler.skip_second_slot_line &&
          slot_scheduler.phase_count >= 9'd44 &&
          slot_scheduler.phase_count < slot_scheduler.third_island_start_count &&
          symbol_mode !== MODE_CONTROL)
        $fatal(1,"ECP line lost Control before tail slot: profile=%0d x=%0d phase=%0d mode=%0d",
               mode_profile, raster_x, slot_scheduler.phase_count, symbol_mode);
      if (slot_scheduler.phase_count >=
              slot_scheduler.second_island_start_count + 9'd44 &&
          slot_scheduler.phase_count < slot_scheduler.third_island_start_count &&
          symbol_mode !== MODE_CONTROL)
        $fatal(1,"second island gap lost Control: profile=%0d x=%0d phase=%0d mode=%0d",
               mode_profile, raster_x, slot_scheduler.phase_count, symbol_mode);

      if (packet_island_committed) begin
        if (slot_scheduler.phase_count <= 9'd43)
          island_phase = slot_scheduler.phase_count;
        else if (slot_scheduler.phase_count < slot_scheduler.third_island_start_count)
          island_phase = slot_scheduler.phase_count - slot_scheduler.second_island_start_count;
        else
          island_phase = slot_scheduler.phase_count - slot_scheduler.third_island_start_count;

        if (island_phase < 8) begin
          if (symbol_mode !== MODE_DATA_PREAMBLE)
            $fatal(1,"committed data island lost its eight-character preamble");
        end else if (island_phase < 10 || island_phase >= 42) begin
          if (symbol_mode !== MODE_DATA_GUARD)
            $fatal(1,"committed data island lost a two-character leading/trailing guard");
        end else if (symbol_mode !== MODE_DATA_PAYLOAD) begin
          $fatal(1,"committed data island payload is not exactly 32 characters");
        end
      end
    end
  end

  task automatic fail(input string message);
    $fatal(1, "%s", message);
  endtask

  task automatic run_mode(input logic [1:0] selected_profile, input string name);
    integer limit;
    integer run_cycles;
    begin
      @(negedge pixel_clk);
      hdmi_audio_enable = 1'b0;
      limit = 0;
      while ((packet_active || packet_loaded) && limit < 200) begin
        @(posedge pixel_clk);
        limit = limit + 1;
      end
      if (limit >= 200) fail({name, ": previous packet did not retire"});
      repeat (20) @(posedge pixel_clk);
      @(negedge pixel_clk);
      mode_profile = selected_profile;
      wait_count = 0;
      while (hdmi_mode_active !== 1'b1 && wait_count < 3000) begin
        @(posedge pixel_clk);
        wait_count = wait_count + 1;
      end
      if (hdmi_mode_active !== 1'b1)
        fail({name, ": HDMI mode did not become active before the next line sync"});
      @(negedge pixel_clk);
      hdmi_audio_enable = 1'b1;
      limit = 0;
      while ((!audio_source.g_hdmi_audio_enabled.pixel_audio_enable ||
              audio_source.g_hdmi_audio_enabled.rd_flush_pending) && limit < 40) begin
        @(posedge pixel_clk);
        limit = limit + 1;
      end
      if (limit >= 40) fail({name, ": audio enable/FIFO flush did not settle"});
      repeat (4) @(posedge pixel_clk);
      case (selected_profile)
        2'd0: run_cycles = 800 * LINES_PER_MODE;
        2'd1: run_cycles = 1650 * LINES_PER_MODE;
        default: run_cycles = 2200 * LINES_PER_MODE;
      endcase
      $display("AUDIO_MODE_START: %s VIC=%0d h_total=%0d cycles=%0d",
        name, profile_vic(selected_profile), h_total, run_cycles);
      repeat (run_cycles) @(posedge pixel_clk);
      @(negedge pixel_clk);
      hdmi_audio_enable = 1'b0;
      repeat (100) @(posedge pixel_clk);
      if (line_prepare_count[selected_profile] < LINES_PER_MODE - 1)
        fail({name, ": too few line_prepare pulses for the declared mode window"});
      if (completion_count[selected_profile] == 0)
        fail({name, ": no HDMI data island completed"});
      if (packet_count[selected_profile] == 0)
        fail({name, ": no HDMI Audio Sample packet reached the packet-start slot"});
      if (acr_count[selected_profile] == 0)
        fail({name, ": no HDMI ACR packet reached the packet-start slot"});
      if (infoframe_count[selected_profile] == 0)
        fail({name, ": no Audio InfoFrame reached the packet-start slot"});
      if (underflow_count[selected_profile] != 0)
        fail({name, ": PCM underflow while the AXIS input remained valid"});
      $display("PROFILE_AUDIO_PASS: %s VIC=%0d samples=%0d ACR=%0d info=%0d completions=%0d",
        name, profile_vic(selected_profile), packet_count[selected_profile],
        acr_count[selected_profile], infoframe_count[selected_profile], completion_count[selected_profile]);
      $display("PROFILE_AUDIO_DIAG: %s line_prepare=%0d packet_active=%b packet_loaded=%b pcm_ready=%b",
        name, line_prepare_count[selected_profile], packet_active, packet_loaded, audio_pcm_tready);
    end
  endtask

  integer i;
  initial begin
    for (i=0;i<4;i=i+1) begin
      packet_count[i]=0; acr_count[i]=0; infoframe_count[i]=0;
      underflow_count[i]=0; completion_count[i]=0; line_prepare_count[i]=0;
    end
    repeat (8) @(posedge pixel_clk);
    @(negedge pixel_clk); resetn=1'b1;
    run_mode(2'd0, "480p60");
    run_mode(2'd1, "720p60");
    run_mode(2'd2, "1080p30");
    run_mode(2'd3, "1080p60");
    $display("TEST_PASS: tb_hdmi_runtime_audio_modes; actual PCM packets traversed source, assembler and line-slot scheduler for all four VICs");
    $finish;
  end
endmodule
