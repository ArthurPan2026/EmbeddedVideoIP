`timescale 1ns/1ps
module tb_hdmi_line_slot_scheduler;
  localparam logic [15:0] H_TOTAL=16'd4400, H_SYNC_START=16'd4100;
  logic [15:0] active_size=16'd3840;
  localparam logic [2:0] MODE_CONTROL=3'd0, MODE_VIDEO=3'd1,
                         MODE_VIDEO_PREAMBLE=3'd2, MODE_DATA_PREAMBLE=3'd3,
                         MODE_VIDEO_GUARD=3'd4, MODE_DATA_GUARD=3'd5,
                         MODE_DATA_PAYLOAD=3'd6;
  logic pixel_clk=0, aresetn=0;
  logic hdmi_mode_request=0, hdmi_mode_active_high, hdmi_mode_active_low;
  logic packet_active=0;
  logic [15:0] test_x=0;
  logic [3:0] line_index=0;
  logic hsync_high, hsync_low;
  logic raw_de, delayed_de;
  logic packet_loaded=0, packet_offer=0, packet_cancel=0;
  logic prep_high, prep_low, start_high, start_low;
  logic [2:0] mode_high, mode_low;
  logic profiles_done_480, profiles_done_720, profiles_done_1080p30, profiles_done_1080p60;
  logic edge_done_wrap, edge_done_invalid;
  integer prepare_events=0, packet_starts=0;
  integer prepare_events_before_reset=0;
  integer control_run_length=0;
  logic extended_control_seen=0;
  integer cycles;
  integer expected_phase;
  logic current_line_active, next_line_active;

  always #5 pixel_clk=~pixel_clk;
  always_comb begin
    hsync_high=(test_x>=H_SYNC_START && test_x<H_SYNC_START+12);
    hsync_low=~hsync_high;
    current_line_active=(line_index==4'd2 || line_index==4'd3 || line_index==4'd6);
    next_line_active=(line_index==4'd1 || line_index==4'd2 || line_index==4'd5);
    delayed_de=current_line_active && (test_x<active_size);
    raw_de=(current_line_active && test_x<30) || (next_line_active && test_x>=H_TOTAL-10);
  end

  always_ff @(posedge pixel_clk or negedge aresetn) begin
    if (!aresetn) begin
      test_x<=0;
      line_index<=0;
    end else if (test_x==H_TOTAL-1) begin
      test_x<=0;
      line_index<=line_index+1'b1;
    end else begin
      test_x<=test_x+1'b1;
    end
  end

  hdmi_line_slot_scheduler #(.VIDEO_LOOKAHEAD_CYCLES(10),
    .SPREAD_PACKET_SLOTS(1'b0), .H_COUNT_WIDTH(16)) dut_high (
    .pixel_clk(pixel_clk), .aresetn(aresetn),
    .h_total(H_TOTAL), .h_active_size(active_size), .h_sync_start(H_SYNC_START),
    .hsync_active_level(1'b1),
    .hdmi_mode_request(hdmi_mode_request), .video_profile_valid(1'b1), .hdmi_mode_active(hdmi_mode_active_high),
    .packet_active(packet_active),
    .video_de_lookahead(raw_de), .video_de_delayed(delayed_de),
    .hsync_delayed(hsync_high), .packet_loaded(packet_loaded),
    .packet_offer(packet_offer), .packet_cancel(packet_cancel),
    .line_prepare(prep_high), .symbol_mode(mode_high), .packet_start(start_high)
  );

  hdmi_line_slot_scheduler #(.VIDEO_LOOKAHEAD_CYCLES(10),
    .SPREAD_PACKET_SLOTS(1'b0), .H_COUNT_WIDTH(16)) dut_low (
    .pixel_clk(pixel_clk), .aresetn(aresetn),
    .h_total(H_TOTAL), .h_active_size(active_size), .h_sync_start(H_SYNC_START),
    .hsync_active_level(1'b0),
    .hdmi_mode_request(hdmi_mode_request), .video_profile_valid(1'b1),
    .hdmi_mode_active(hdmi_mode_active_low),
    .packet_active(packet_active),
    .video_de_lookahead(raw_de), .video_de_delayed(delayed_de),
    .hsync_delayed(hsync_low), .packet_loaded(packet_loaded),
    .packet_offer(packet_offer), .packet_cancel(packet_cancel),
    .line_prepare(prep_low), .symbol_mode(mode_low), .packet_start(start_low)
  );

  hdmi_line_slot_profile_case #(
    .PROFILE_ID(1), .H_TOTAL_VALUE(800), .H_ACTIVE_VALUE(640),
    .H_SYNC_START_VALUE(656), .TEST_PROFILE_UPDATE(1'b1)
  ) profile_480p60 (.pixel_clk(pixel_clk), .aresetn(aresetn), .done(profiles_done_480));

  hdmi_line_slot_profile_case #(
    .PROFILE_ID(2), .H_TOTAL_VALUE(1650), .H_ACTIVE_VALUE(1280),
    .H_SYNC_START_VALUE(1390), .TEST_PROFILE_UPDATE(1'b0)
  ) profile_720p60 (.pixel_clk(pixel_clk), .aresetn(aresetn), .done(profiles_done_720));

  hdmi_line_slot_profile_case #(
    .PROFILE_ID(3), .H_TOTAL_VALUE(2200), .H_ACTIVE_VALUE(1920),
    .H_SYNC_START_VALUE(2008), .TEST_PROFILE_UPDATE(1'b0)
  ) profile_1080p30 (.pixel_clk(pixel_clk), .aresetn(aresetn), .done(profiles_done_1080p30));

  hdmi_line_slot_profile_case #(
    .PROFILE_ID(4), .H_TOTAL_VALUE(2200), .H_ACTIVE_VALUE(1920),
    .H_SYNC_START_VALUE(2008), .TEST_PROFILE_UPDATE(1'b0)
  ) profile_1080p60 (.pixel_clk(pixel_clk), .aresetn(aresetn), .done(profiles_done_1080p60));

  hdmi_line_slot_edge_probe #(.TEST_WRAP(1'b1)) edge_wrap (
    .pixel_clk(pixel_clk), .done(edge_done_wrap)
  );
  hdmi_line_slot_edge_probe #(.TEST_WRAP(1'b0)) edge_invalid (
    .pixel_clk(pixel_clk), .done(edge_done_invalid)
  );

  always @(posedge pixel_clk) begin
    if (aresetn) begin
      #1;
      if (dut_high.x_count !== dut_low.x_count || prep_high !== prep_low ||
          mode_high !== mode_low || start_high !== start_low ||
          hdmi_mode_active_high !== hdmi_mode_active_low)
        $fatal(1,"HSYNC正/负极性同步结果不一致");
      if (prep_high) begin
        prepare_events=prepare_events+1;
        if (dut_high.x_count!==active_size-16'd20)
          $fatal(1,"line_prepare不在每行准备点触发");
      end
      if (hdmi_mode_active_high && !delayed_de && mode_high===MODE_CONTROL) begin
        if (control_run_length < 32)
          control_run_length=control_run_length+1;
        if (control_run_length >= 32)
          extended_control_seen=1;
      end else begin
        control_run_length=0;
      end
      if (start_high) begin
        packet_starts=packet_starts+1;
        if (dut_high.x_count!==H_SYNC_START+12+9 &&
            dut_high.x_count!==H_SYNC_START+12+56+9)
          $fatal(1,"数据包未在对应数据岛的前保护带最后一拍启动");
      end
      if (dut_high.timing_locked && hdmi_mode_active_high && (packet_loaded || packet_offer) && !delayed_de && !raw_de) begin
        if ((dut_high.x_count>=H_SYNC_START+12 && dut_high.x_count<H_SYNC_START+56) ||
            (dut_high.x_count>=H_SYNC_START+68 && dut_high.x_count<H_SYNC_START+112)) begin
          if (dut_high.x_count < H_SYNC_START+56)
            expected_phase=dut_high.x_count-(H_SYNC_START+12);
          else
            expected_phase=dut_high.x_count-(H_SYNC_START+68);
          if (expected_phase<8) begin
            if (mode_high!==MODE_DATA_PREAMBLE)
              $fatal(1,"数据岛前导应为8个字符");
          end else if (expected_phase<10 || expected_phase>=42) begin
            if (mode_high!==MODE_DATA_GUARD)
              $fatal(1,"数据岛前后保护带应各为2个字符");
          end else if (mode_high!==MODE_DATA_PAYLOAD) begin
            $fatal(1,"数据岛负载应为32个字符");
          end
        end else if (dut_high.x_count>=H_SYNC_START+56 &&
                     dut_high.x_count<H_SYNC_START+68 &&
                     mode_high!==MODE_CONTROL) begin
          $fatal(1,"独立数据岛之间必须保留12个Control字符");
        end
      end
    end
  end

  initial begin
    repeat(3) @(posedge pixel_clk);
    @(negedge pixel_clk); aresetn=1; hdmi_mode_request=1;
    wait (hdmi_mode_active_high && hdmi_mode_active_low);
    @(negedge pixel_clk); packet_loaded=1;
    // HDMI mode: 运行活动行和垂直消隐行，VDE低时仍应逐行提供 packet slot。
    repeat(H_TOTAL*7+30) @(posedge pixel_clk);
    if (prepare_events<5)
      $fatal(1,"活动区与VBlank行的line_prepare数量不足：%0d",prepare_events);
    if (packet_starts<5)
      $fatal(1,"VBlank期间没有持续插入数据包：%0d",packet_starts);
    if (!extended_control_seen)
      $fatal(1,"HDMI blanking did not provide a 32-character extended control period");

    // DVI mode must pass only TMDS video/control and never schedule HDMI guard bands or islands.
    @(negedge pixel_clk); packet_loaded=0; hdmi_mode_request=0;
    wait (!hdmi_mode_active_high && !hdmi_mode_active_low);
    repeat(H_TOTAL*2) begin
      @(posedge pixel_clk); #1;
      if (delayed_de && mode_high!==MODE_VIDEO)
        $fatal(1,"DVI活动区必须只输出TMDS视频编码");
      if (!delayed_de && mode_high!==MODE_CONTROL)
        $fatal(1,"DVI消隐区不得插入HDMI前导、保护带或数据岛");
    end
    @(negedge pixel_clk); hdmi_mode_request=1; packet_loaded=0;
    wait (hdmi_mode_active_high && hdmi_mode_active_low);
    @(negedge pixel_clk); packet_loaded=1;

    // Assert reset in the middle of an active data-island phase.
    prepare_events_before_reset=prepare_events;
    wait (dut_high.phase_active && dut_high.phase_count==7'd13);
    @(negedge pixel_clk); packet_loaded=0; aresetn=0; active_size=16'd1280;
    #1;
    if (dut_high.phase_active !== 1'b0 || dut_high.phase_count !== 7'd0 ||
        dut_low.phase_active !== 1'b0 || dut_low.phase_count !== 7'd0)
      $fatal(1,"异步复位未立即清除数据岛相位");
    repeat(2) @(posedge pixel_clk);
    @(negedge pixel_clk); aresetn=1;
    wait (hdmi_mode_active_high && hdmi_mode_active_low);
    @(negedge pixel_clk); packet_loaded=1;
    repeat(H_TOTAL+80) @(posedge pixel_clk);
    if (!dut_high.timing_locked || !dut_low.timing_locked)
      $fatal(1,"复位后未重新锁定HSYNC边沿");
    if (prepare_events <= prepare_events_before_reset)
      $fatal(1,"reset后未根据新的profile宽度更新line_prepare坐标");
    wait (profiles_done_480 && profiles_done_720 && profiles_done_1080p30 &&
          profiles_done_1080p60 && edge_done_wrap && edge_done_invalid);
    $display("TEST_PASS: hdmi_line_slot_scheduler, prepare=%0d packets=%0d",prepare_events,packet_starts);
    $finish;
  end
endmodule


module hdmi_line_slot_profile_case #(
  parameter integer PROFILE_ID = 0,
  parameter integer H_TOTAL_VALUE = 800,
  parameter integer H_ACTIVE_VALUE = 640,
  parameter integer H_SYNC_START_VALUE = 656,
  parameter bit TEST_PROFILE_UPDATE = 1'b0
) (
  input logic pixel_clk,
  input logic aresetn,
  output logic done
);
  localparam logic [2:0] MODE_CONTROL=3'd0, MODE_DATA_PREAMBLE=3'd3,
                         MODE_DATA_GUARD=3'd5, MODE_DATA_PAYLOAD=3'd6;
  localparam logic [11:0] H_TOTAL_PROFILE=H_TOTAL_VALUE;
  localparam logic [11:0] H_ACTIVE_PROFILE=H_ACTIVE_VALUE;
  logic [11:0] test_x=12'd0;
  logic [3:0] line_index=4'd0;
  logic [11:0] profile_sync_start=H_SYNC_START_VALUE;
  logic hsync;
  logic packet_loaded=1'b0, packet_offer=1'b0, packet_cancel=1'b0;
  logic hdmi_mode_active;
  logic line_prepare;
  logic packet_prepare_second_window;
  logic [2:0] symbol_mode;
  logic symbol_payload_active;
  logic packet_start;
  logic update_issued=1'b0, geometry_reset_seen=1'b0;
  logic line_has_packet;
  logic expected_packet_start;
  integer phase_base;
  integer expected_phase;

  always_comb begin
    hsync=(test_x>=profile_sync_start &&
           test_x<profile_sync_start+12'd12);
    line_has_packet=hdmi_mode_active && !packet_cancel &&
                    (packet_loaded || packet_offer);
  end

  always_ff @(posedge pixel_clk or negedge aresetn) begin
    if (!aresetn) begin
      test_x<=12'd0;
      line_index<=4'd0;
    end else if (test_x==H_TOTAL_PROFILE-12'd1) begin
      test_x<=12'd0;
      line_index<=line_index+1'b1;
    end else begin
      test_x<=test_x+1'b1;
    end
  end

  always @(negedge pixel_clk) begin
    if (aresetn && !done) begin
      case (line_index)
        4'd0: begin packet_loaded=1'b0; packet_offer=1'b0; packet_cancel=1'b0; end
        4'd1: begin packet_loaded=1'b0; packet_offer=1'b1; packet_cancel=1'b0; end
        4'd2: begin packet_loaded=1'b1; packet_offer=1'b0; packet_cancel=1'b1; end
        default: begin packet_loaded=1'b1; packet_offer=1'b0; packet_cancel=1'b0; end
      endcase
      if (TEST_PROFILE_UPDATE && !update_issued && line_index==4'd4 &&
          dut.phase_active && dut.phase_count===6'd13) begin
        profile_sync_start=12'(H_SYNC_START_VALUE+4);
        update_issued=1'b1;
      end
    end
  end

  hdmi_line_slot_scheduler #(.VIDEO_LOOKAHEAD_CYCLES(10),
    .SPREAD_PACKET_SLOTS(1'b0), .H_COUNT_WIDTH(12)) dut (
    .pixel_clk(pixel_clk), .aresetn(aresetn),
    .h_total(H_TOTAL_PROFILE), .h_active_size(H_ACTIVE_PROFILE),
    .h_sync_start(profile_sync_start), .hsync_active_level(1'b1),
    .hdmi_mode_request(1'b1), .video_profile_valid(1'b1),
    .hdmi_mode_active(hdmi_mode_active), .packet_active(1'b0),
    .video_de_lookahead(1'b0), .video_de_delayed(1'b0),
    .hsync_delayed(hsync), .packet_loaded(packet_loaded),
    .packet_offer(packet_offer), .packet_cancel(packet_cancel),
    .line_prepare(line_prepare),
    .packet_prepare_second_window(packet_prepare_second_window),
    .symbol_mode(symbol_mode), .symbol_payload_active(symbol_payload_active),
    .packet_start(packet_start)
  );

  always @(posedge pixel_clk) begin
    if (aresetn && !done) begin
      #1;
      if (symbol_payload_active !== (symbol_mode == MODE_DATA_PAYLOAD))
        $fatal(1,"payload-active sideband differs from symbol_mode");
      if (!dut.profile_geometry_changed && dut.profile_h_total_last_q !==
          (H_TOTAL_PROFILE - 12'd1))
        $fatal(1,"profile %0d cached line-wrap coordinate mismatch",PROFILE_ID);
      if (line_index>=4'd1 && dut.x_count==H_ACTIVE_PROFILE-12'd20 && !line_prepare)
        $fatal(1,"profile %0d line_prepare坐标错误",PROFILE_ID);
      if (packet_prepare_second_window !==
          (dut.phase_active && dut.phase_count>=9'd44 && dut.phase_count<=9'd54))
        $fatal(1,"profile %0d packet preparation window shifted from the original phase coordinates",PROFILE_ID);

      if (TEST_PROFILE_UPDATE && update_issued && !geometry_reset_seen) begin
        if (dut.phase_active !== 1'b0 || dut.phase_count !== 7'd0)
          $fatal(1,"profile %0d几何更新未清除当前数据岛相位",PROFILE_ID);
        if (dut.phase_start_x !== profile_sync_start+12'd11)
          $fatal(1,"profile %0d几何更新未预解码新phase_start_x",PROFILE_ID);
        geometry_reset_seen=1'b1;
      end

      if ((line_index<=4'd3) ||
          (TEST_PROFILE_UPDATE && geometry_reset_seen && line_index>=4'd5)) begin
        phase_base=H_SYNC_START_VALUE+12;
        if (TEST_PROFILE_UPDATE && line_index>=4'd5)
          phase_base=profile_sync_start+12;

        expected_packet_start=1'b0;
        if (line_has_packet && packet_loaded && !packet_cancel &&
            ((dut.x_count==phase_base+9) ||
             (dut.x_count==phase_base+56+9)))
          expected_packet_start=1'b1;
        if (packet_start !== expected_packet_start)
          $fatal(1,"profile %0d packet_start坐标或宽度错误：x=%0d",PROFILE_ID,test_x);

        if ((dut.x_count>=phase_base && dut.x_count<phase_base+44) ||
            (dut.x_count>=phase_base+56 && dut.x_count<phase_base+100)) begin
          if (dut.x_count < phase_base+44)
            expected_phase=dut.x_count-phase_base;
          else
            expected_phase=dut.x_count-(phase_base+56);
          if (!dut.phase_active || dut.phase_count!==7'(expected_phase+(dut.x_count>=phase_base+56 ? 56 : 0)))
            $fatal(1,"profile %0d坐标%0d相位错误，期望%0d active=%0b count=%0d",
                   PROFILE_ID,test_x,expected_phase,dut.phase_active,dut.phase_count);

          if (!line_has_packet) begin
            if (symbol_mode!==MODE_CONTROL)
              $fatal(1,"profile %0d无可用包时不应输出数据岛",PROFILE_ID);
          end else if (expected_phase<8) begin
            if (symbol_mode!==MODE_DATA_PREAMBLE)
              $fatal(1,"profile %0d phase %0d应为数据前导",PROFILE_ID,expected_phase);
          end else if (expected_phase<10 || expected_phase>=42) begin
            if (symbol_mode!==MODE_DATA_GUARD)
              $fatal(1,"profile %0d phase %0d应为保护带",PROFILE_ID,expected_phase);
          end else if (symbol_mode!==MODE_DATA_PAYLOAD) begin
            $fatal(1,"profile %0d phase %0d应为数据负载",PROFILE_ID,expected_phase);
          end
        end else if (dut.x_count>=phase_base+44 && dut.x_count<phase_base+56) begin
          if (!dut.phase_active || dut.phase_count!==7'(dut.x_count-phase_base))
            $fatal(1,"profile %0d两个数据岛之间的Control相位丢失",PROFILE_ID);
          if (symbol_mode!==MODE_CONTROL)
            $fatal(1,"profile %0d两个数据岛之间必须输出Control",PROFILE_ID);
        end else if (dut.x_count==phase_base+100 && dut.phase_active) begin
          $fatal(1,"profile %0d第二个数据岛结束后相位仍活动",PROFILE_ID);
        end
      end

      if (!TEST_PROFILE_UPDATE && line_index==4'd3 &&
          dut.x_count==H_SYNC_START_VALUE+12+100)
        done=1'b1;
      if (TEST_PROFILE_UPDATE && geometry_reset_seen &&
          line_index>=4'd5 && dut.x_count==profile_sync_start+12'd12+12'd100)
        done=1'b1;
    end
  end

  initial done=1'b0;
endmodule


module hdmi_line_slot_edge_probe #(
  parameter bit TEST_WRAP = 1'b0
) (
  input logic pixel_clk,
  output logic done
);
  localparam logic [6:0] EXTERNAL_TOTAL=7'd100;
  localparam logic [6:0] H_SYNC_START=TEST_WRAP ? 7'd80 : 7'd40;
  logic aresetn=1'b0;
  logic [6:0] h_total=7'd100;
  logic [6:0] test_x=7'd0;
  logic [6:0] x_count_view;
  logic hsync;
  logic phase_active_view;
  logic [5:0] phase_count_view;
  logic saw_phase=1'b0;

  assign hsync=(test_x>=H_SYNC_START && test_x<H_SYNC_START+7'd12);

  always_ff @(posedge pixel_clk or negedge aresetn) begin
    if (!aresetn)
      test_x<=7'd0;
    else if (test_x==EXTERNAL_TOTAL-7'd1)
      test_x<=7'd0;
    else
      test_x<=test_x+1'b1;
  end

  hdmi_line_slot_scheduler #(.VIDEO_LOOKAHEAD_CYCLES(10),
    .SPREAD_PACKET_SLOTS(1'b0), .H_COUNT_WIDTH(7)) dut (
    .pixel_clk(pixel_clk), .aresetn(aresetn),
    .h_total(h_total), .h_active_size(7'd40), .h_sync_start(H_SYNC_START),
    .hsync_active_level(1'b1), .hdmi_mode_request(1'b0),
    .video_profile_valid(1'b1), .hdmi_mode_active(),
    .packet_active(1'b0), .video_de_lookahead(1'b0), .video_de_delayed(1'b0),
    .hsync_delayed(hsync), .packet_loaded(1'b0), .packet_offer(1'b0),
    .packet_cancel(1'b0), .line_prepare(), .symbol_mode(), .packet_start()
  );

  assign x_count_view=dut.x_count;
  assign phase_active_view=dut.phase_active;
  assign phase_count_view=dut.phase_count;

  initial begin
    done=1'b0;
    repeat(2) @(posedge pixel_clk);
    @(negedge pixel_clk); aresetn=1'b1;
    if (TEST_WRAP) begin
      do begin
        @(posedge pixel_clk); #1;
        if (phase_active_view)
          saw_phase=1'b1;
        if (saw_phase && x_count_view==7'd0) begin
          if (phase_active_view !== 1'b0 || phase_count_view !== 6'd0 ||
              x_count_view !== 7'd0)
            $fatal(1,"h_total行回绕未清除数据岛相位");
          done=1'b1;
        end
      end while (!done);
    end else begin
      wait (phase_active_view && phase_count_view==6'd3);
      @(negedge pixel_clk); h_total=7'd0;
      @(posedge pixel_clk); #1;
      if (phase_active_view !== 1'b0 || phase_count_view !== 6'd0 ||
          x_count_view !== 7'd0)
        $fatal(1,"h_total无效时未清除数据岛相位和水平计数");
      repeat(2) @(negedge pixel_clk);
      h_total=EXTERNAL_TOTAL;
      wait (phase_active_view && phase_count_view==6'd0);
      if (dut.phase_start_x !== H_SYNC_START+7'd11)
        $fatal(1,"恢复有效profile后phase_start_x错误");
      if (dut.profile_h_total_last_q !== (EXTERNAL_TOTAL-7'd1))
        $fatal(1,"恢复有效profile后line-wrap阈值错误");
      done=1'b1;
    end
  end
endmodule
