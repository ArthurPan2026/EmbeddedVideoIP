`timescale 1ns/1ps
// 仿真接收端。外部提供每个位周期一次的稳定采样，字边界由 TMDS 时钟恢复。
module hdmi_14b_cts_scoreboard #(
  parameter integer LOCK_SYMBOLS = 4,
  parameter bit MEASURE_TIMING = 0,
  parameter bit DECODE_VIDEO = 0
) (
  input logic resetn, serial_sample_clk,
  input logic tmds_clk_p, tmds_clk_n,
  input logic [2:0] tmds_data_p, tmds_data_n,
  output bit locked,
  output int unsigned errors, control_symbols, video_symbols, video_periods,
  output int unsigned data_islands, packet_count,
  output int unsigned avi_packets, audio_info_packets, audio_sample_packets, acr_packets,
  output logic [7:0] last_avi_vic
);
  localparam logic [9:0] CLK_WORD = 10'b1111100000;
  localparam logic [9:0] C00 = 10'b1101010100, C01 = 10'b0010101011;
  localparam logic [9:0] VIDEO_GUARD = 10'b1011001100, GUARD = 10'b0100110011;
  typedef enum {SEARCH_CONTROL, IDLE, PREAMBLE, LEADING_GUARD, VIDEO_START,
                PAYLOAD, PACKET_BOUNDARY, TRAILING_GUARD} state_t;
  state_t state;
  logic [9:0] clock_word, lane [0:2];
  int unsigned samples, gap, clock_matches, preamble_count, guard_count, packet_bit, island_packets;
  bit data_preamble;
  logic [31:0] header;
  logic [63:0] body [0:3];
  bit [1023:0] video_codes;
  int unsigned tick, video_run, frame_active_lines;
  int unsigned hs_rise, vs_rise;
  int unsigned measured_h_total, measured_h_high, measured_h_active;
  int unsigned measured_frame_pixels, measured_v_high_pixels, measured_v_active;
  int unsigned control_run, plain_run, min_control_period, min_control_end, last_ecp, max_ecp_gap;
  int unsigned last_avi_tick, max_avi_gap, last_audio_info_tick, max_audio_info_gap;
  bit sync_seen, previous_hs, previous_vs, previous_de, video_start_seen;
  bit control_start_seen;
  int lane_disparity [0:2];
  bit decoded_de;
  logic [23:0] decoded_rbg;

  task automatic decode_video(input bit de);
    logic [9:0] word_value;
    logic [7:0] q, value;
    int ones;
    bit inverted;
    decoded_de = de;
    for (int ch = 0; ch < 3; ch++) begin
      if (!de) lane_disparity[ch] = 0;
      else begin
        word_value = lane[ch];
        q = word_value[7:0] ^ {8{word_value[9]}};
        ones = $countones(q);
        if (lane_disparity[ch] == 0 || ones == 4) inverted = !word_value[8];
        else inverted = (lane_disparity[ch] > 0 && ones > 4) ||
                        (lane_disparity[ch] < 0 && ones < 4);
        if (word_value[9] !== inverted) reject($sformatf("TMDS 运行视差错误：通道 %0d", ch));
        lane_disparity[ch] += 2 * $countones(word_value) - 10;
        value[0] = q[0];
        for (int b = 1; b < 8; b++) value[b] = q[b] ^ q[b-1] ^ !word_value[8];
        case (ch)
          0: decoded_rbg[15:8] = value;
          1: decoded_rbg[7:0] = value;
          2: decoded_rbg[23:16] = value;
        endcase
      end
    end
  endtask

  task automatic record_measurement(ref int unsigned measurement, input int unsigned value,
                                    input string description);
    if (measurement != 0 && measurement != value)
      reject($sformatf("%s 发生变化: %0d -> %0d", description, measurement, value));
    measurement = value;
  endtask

  task automatic measure_symbol(input bit de, control, plain, sync_valid,
                                input logic [1:0] sync_bits);
    tick++;
    if (de && !previous_de) begin
      video_run = 0;
      video_start_seen = tick > 1;
    end
    if (de) video_run++;
    else if (previous_de && video_start_seen) begin
      record_measurement(measured_h_active, video_run, "H_ACTIVE");
      frame_active_lines++;
    end
    previous_de = de;

    if (control) begin
      if (control_run == 0) control_start_seen = tick > 1;
      control_run++;
    end else if (control_run != 0) begin
      if (control_start_seen && (min_control_period == 0 || control_run < min_control_period)) begin
        min_control_period = control_run;
        min_control_end = tick;
      end
      control_run = 0;
    end
    if (plain) begin
      plain_run++;
      if (plain_run == 32) begin
        if (tick - last_ecp > max_ecp_gap) max_ecp_gap = tick - last_ecp;
        last_ecp = tick;
      end
    end else plain_run = 0;

    if (!sync_valid) return;
    if (sync_seen) begin
      if (sync_bits[0] && !previous_hs) begin
        if (hs_rise != 0) record_measurement(measured_h_total, tick - hs_rise, "H_TOTAL");
        hs_rise = tick;
      end
      if (!sync_bits[0] && previous_hs) begin
        if (hs_rise != 0) record_measurement(measured_h_high, tick - hs_rise, "HSYNC 高电平宽度");
      end
      if (sync_bits[1] && !previous_vs) begin
        if (vs_rise != 0) begin
          record_measurement(measured_frame_pixels, tick - vs_rise, "帧长度");
          record_measurement(measured_v_active, frame_active_lines, "V_ACTIVE");
        end
        vs_rise = tick;
        frame_active_lines = 0;
      end
      if (!sync_bits[1] && previous_vs && vs_rise != 0)
        record_measurement(measured_v_high_pixels, tick - vs_rise, "VSYNC 高电平宽度");
    end
    sync_seen = 1;
    previous_hs = sync_bits[0];
    previous_vs = sync_bits[1];
  endtask

  function automatic bit is_control(input logic [9:0] word_value);
    case (word_value)
      C00, C01, 10'b0101010100, 10'b1010101011: return 1;
      default: return 0;
    endcase
  endfunction

  function automatic logic [4:0] terc4(input logic [9:0] word_value);
    case (word_value)
      10'b1010011100: return 5'h10;
      10'b1001100011: return 5'h11;
      10'b1011100100: return 5'h12;
      10'b1011100010: return 5'h13;
      10'b0101110001: return 5'h14;
      10'b0100011110: return 5'h15;
      10'b0110001110: return 5'h16;
      10'b0100111100: return 5'h17;
      10'b1011001100: return 5'h18;
      10'b0100111001: return 5'h19;
      10'b0110011100: return 5'h1A;
      10'b1011000110: return 5'h1B;
      10'b1010001110: return 5'h1C;
      10'b1001110001: return 5'h1D;
      10'b0101100011: return 5'h1E;
      10'b1011000011: return 5'h1F;
      default: return 5'h00;
    endcase
  endfunction

  initial begin : build_video_codebook
    logic [7:0] value, q;
    bit use_xnor;
    video_codes = '0;
    for (int v = 0; v < 256; v++) begin
      value = 8'(v);
      use_xnor = $countones(value) > 4 || ($countones(value) == 4 && !value[0]);
      q[0] = value[0];
      for (int b = 1; b < 8; b++) q[b] = q[b-1] ^ value[b] ^ use_xnor;
      if ($countones(q) != 4 || !use_xnor) video_codes[{1'b0, !use_xnor, q}] = 1;
      if ($countones(q) != 4 || use_xnor) video_codes[{1'b1, !use_xnor, ~q}] = 1;
    end
  end

  function automatic logic [7:0] syndrome(input logic [63:0] word_value, input int width);
    logic [7:0] remainder;
    remainder = '0;
    for (int b = 0; b < width; b++)
      remainder = (remainder >> 1) ^ ((remainder[0] ^ word_value[b]) ? 8'h83 : 8'h00);
    return remainder;
  endfunction

  task automatic reject(input string reason);
    if (errors == 0)
      $display("CTS_SCOREBOARD_ERROR %m t=%0t state=%0d lanes=%03h/%03h/%03h %s",
               $time, state, lane[0], lane[1], lane[2], reason);
    errors++;
  endtask

  task automatic check_packet;
    bit valid;
    logic [7:0] checksum;
    valid = syndrome({32'b0, header}, 32) === 8'h00;
    for (int slot = 0; slot < 4; slot++)
      valid &= syndrome(body[slot], 64) === 8'h00;
    if (!valid) begin
      reject($sformatf("BCH header=%08h", header));
      return;
    end

    case (header[7:0])
      8'h82, 8'h84: begin
        if (header[23:8] !== ((header[7:0] == 8'h82) ? 16'h0D02 : 16'h0A01)) begin
          reject("InfoFrame 版本或长度错误");
          return;
        end
        checksum = header[7:0] + header[15:8] + header[23:16];
        for (int b = 0; b <= int'(header[23:16]); b++)
          checksum += body[b/7][8*(b%7) +: 8];
        if (checksum !== 8'h00) begin
          reject("InfoFrame 校验和错误");
          return;
        end
        if (header[7:0] == 8'h82) begin
          avi_packets++;
          last_avi_vic = body[0][39:32];
          if (MEASURE_TIMING) begin
            if (tick + 1 - last_avi_tick > max_avi_gap) max_avi_gap = tick + 1 - last_avi_tick;
            last_avi_tick = tick + 1;
          end
        end else begin
          audio_info_packets++;
          if (MEASURE_TIMING) begin
            if (tick + 1 - last_audio_info_tick > max_audio_info_gap)
              max_audio_info_gap = tick + 1 - last_audio_info_tick;
            last_audio_info_tick = tick + 1;
          end
        end
      end
      8'h01: begin
        if (header[23:8] !== 16'h0000 || {body[0][39:36], body[0][55:40]} === 20'b0 ||
            {body[0][11:8], body[0][31:16]} === 20'b0 ||
            body[0][55:0] !== body[1][55:0] || body[0][55:0] !== body[2][55:0] ||
            body[0][55:0] !== body[3][55:0]) begin
          reject("ACR 头或子包错误");
          return;
        end
        acr_packets++;
      end
      8'h02: audio_sample_packets++;
      default: begin end
    endcase
    packet_count++;
  endtask

  task automatic decode_symbol;
    bit plain_control, all_control, video_guard, data_guard, legal_video;
    bit de, control, sync_valid;
    logic [1:0] sync_bits;
    logic [4:0] n0, n1, n2;
    de = 0;
    control = 0;
    sync_valid = 0;
    sync_bits = '0;
    all_control = is_control(lane[0]) && is_control(lane[1]) && is_control(lane[2]);
    plain_control = all_control && lane[1] == C00 && lane[2] == C00;
    video_guard = lane[0] == VIDEO_GUARD && lane[1] == GUARD && lane[2] == VIDEO_GUARD;
    legal_video = video_codes[lane[0]] && video_codes[lane[1]] && video_codes[lane[2]];
    if (MEASURE_TIMING) begin
      // 蓝通道控制字符和有效数据岛均携带原始同步电平。
      control = all_control && (state == SEARCH_CONTROL || state == IDLE || state == PREAMBLE);
      if (control) begin
        sync_valid = 1;
        case (lane[0])
          C00: sync_bits = 2'b00;
          C01: sync_bits = 2'b01;
          10'b0101010100: sync_bits = 2'b10;
          10'b1010101011: sync_bits = 2'b11;
          default: sync_valid = 0;
        endcase
      end
    end
    case (state)
      SEARCH_CONTROL: if (plain_control) begin
        state = IDLE;
        control_symbols++;
      end
      IDLE: begin
        if (plain_control) control_symbols++;
        else if (all_control && lane[1] == C01 && (lane[2] == C00 || lane[2] == C01)) begin
          data_preamble = lane[2] == C01;
          preamble_count = 1;
          state = PREAMBLE;
        end else if (!video_guard && legal_video) begin
          video_symbols++;
          de = 1;
        end
        else reject("非法控制或视频符号");
      end
      PREAMBLE: begin
        if (!all_control || lane[1] != C01 || lane[2] != (data_preamble ? C01 : C00))
          reject("前导符号必须连续出现 8 次");
        else if (++preamble_count == 8) begin
          guard_count = 0;
          state = LEADING_GUARD;
        end
      end
      VIDEO_START: begin
        if (!legal_video || video_guard) reject("视频保护带后缺少视频符号");
        else begin
          video_periods++;
          video_symbols++;
          de = 1;
          state = IDLE;
        end
      end
      default: begin
        n0 = terc4(lane[0]);
        if (MEASURE_TIMING && n0[4] && (state != LEADING_GUARD || data_preamble)) begin
          sync_valid = 1;
          sync_bits = n0[1:0];
        end
        data_guard = n0[4:2] == 3'b111 && lane[1] == GUARD && lane[2] == GUARD;
        if (state == LEADING_GUARD) begin
          if (!(data_preamble ? data_guard : video_guard)) reject("前置保护带错误");
          else if (++guard_count == 2) begin
            state = data_preamble ? PAYLOAD : VIDEO_START;
            packet_bit = 0;
            island_packets = 0;
          end
        end else if (state == TRAILING_GUARD) begin
          if (!data_guard) reject("后置保护带缺少第二个符号");
          else begin
            data_islands++;
            state = IDLE;
          end
        end else if (state == PACKET_BOUNDARY && data_guard) state = TRAILING_GUARD;
        else begin
          n1 = terc4(lane[1]);
          n2 = terc4(lane[2]);
          if (!n0[4] || !n1[4] || !n2[4] || island_packets >= 18)
            reject("数据岛负载 TERC4 或包数量错误");
          else if (n0[3] !== (island_packets != 0 || packet_bit != 0))
            reject("数据岛首符号 D3 错误");
          else begin
            state = PAYLOAD;
            header[packet_bit] = n0[2];
            for (int slot = 0; slot < 4; slot++) begin
              body[slot][2*packet_bit] = n1[slot];
              body[slot][2*packet_bit+1] = n2[slot];
            end
            if (packet_bit == 31) begin
              check_packet();
              island_packets++;
              packet_bit = 0;
              state = PACKET_BOUNDARY;
            end else packet_bit++;
          end
        end
      end
    endcase
    if (MEASURE_TIMING && state != SEARCH_CONTROL)
      measure_symbol(de, control, control && plain_control, sync_valid, sync_bits);
    if (DECODE_VIDEO) decode_video(de);
  endtask

  always @(posedge serial_sample_clk or negedge resetn) begin
    if (!resetn) begin
      clock_word = '0;
      for (int ch = 0; ch < 3; ch++) lane[ch] = '0;
      samples = 0;
      gap = 0;
      clock_matches = 0;
      locked = 0;
      state = SEARCH_CONTROL;
      preamble_count = 0;
      guard_count = 0;
      packet_bit = 0;
      island_packets = 0;
      data_preamble = 0;
      header = '0;
      for (int slot = 0; slot < 4; slot++) body[slot] = '0;
      errors = 0;
      control_symbols = 0;
      video_symbols = 0;
      video_periods = 0;
      data_islands = 0;
      packet_count = 0;
      avi_packets = 0;
      audio_info_packets = 0;
      audio_sample_packets = 0;
      acr_packets = 0;
      last_avi_vic = '0;
      tick = 0;
      video_run = 0;
      frame_active_lines = 0;
      hs_rise = 0;
      vs_rise = 0;
      measured_h_total = 0;
      measured_h_high = 0;
      measured_h_active = 0;
      measured_frame_pixels = 0;
      measured_v_high_pixels = 0;
      measured_v_active = 0;
      control_run = 0;
      plain_run = 0;
      min_control_period = 0;
      min_control_end = 0;
      last_ecp = 0;
      max_ecp_gap = 0;
      last_avi_tick = 0;
      max_avi_gap = 0;
      last_audio_info_tick = 0;
      max_audio_info_gap = 0;
      sync_seen = 0;
      previous_hs = 0;
      previous_vs = 0;
      previous_de = 0;
      video_start_seen = 0;
      control_start_seen = 0;
      decoded_de = 0;
      decoded_rbg = '0;
      foreach (lane_disparity[ch]) lane_disparity[ch] = 0;
    end else begin
      if ((^{tmds_clk_p, tmds_data_p}) === 1'bx ||
          {tmds_clk_n, tmds_data_n} !== ~{tmds_clk_p, tmds_data_p})
        reject("差分采样无效");
      clock_word = {tmds_clk_p, clock_word[9:1]};
      for (int ch = 0; ch < 3; ch++) lane[ch] = {tmds_data_p[ch], lane[ch][9:1]};
      if (samples < 10) samples++;
      gap++;
      if (locked) begin
        if (gap == 10) begin
          gap = 0;
          if (clock_word !== CLK_WORD) begin
            reject("TMDS 时钟字失锁");
            locked = 0;
            clock_matches = 0;
            state = SEARCH_CONTROL;
          end else decode_symbol();
        end
      end else if (samples == 10 && clock_word === CLK_WORD) begin
        clock_matches = gap == 10 ? clock_matches + 1 : 1;
        gap = 0;
        if (clock_matches >= LOCK_SYMBOLS) begin
          locked = 1;
          decode_symbol();
        end
      end
    end
  end
endmodule
