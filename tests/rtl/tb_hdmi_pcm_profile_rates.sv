`timescale 1ns/1ps
module tb_hdmi_pcm_profile_rates;
  localparam integer NUM_RATES = 7;
  // The slowest supported ACR packet cadence is 900 Hz (44.1 kHz / N=6272).
  // 900k pixels covers at least four complete ACR line intervals even at 1080p60.
  localparam integer SAMPLE_PHASE_TEST_CYCLES = 900_000;
  logic pixel_clk=0, audio_pcm_clk=0, resetn=0;
  logic line_prepare=0, vsync=0, linegen_enable=0;
  logic hdmi_mode_active=1, hdmi_audio_enable=0, packet_ready=1;
  logic [31:0] pixel_clock_hz=0, h_total=0;
  logic [7:0] video_vic=8'd1;
  logic [47:0] audio_pcm_tdata=0;
  logic audio_pcm_tvalid=0, sample_observe=0;
  wire [NUM_RATES-1:0] pcm_tready;
  wire [NUM_RATES-1:0] packet_valid, packet_cancel, packet_cancel_link;
  wire [NUM_RATES-1:0] audio_underflow, audio_overflow;
  wire [NUM_RATES-1:0] sample_due, pixel_audio_enable, rd_flush_pending;
  wire [NUM_RATES-1:0] profile_params_changed;
  wire [23:0] packet_header [0:NUM_RATES-1];
  wire [55:0] packet_sub0 [0:NUM_RATES-1];
  wire [55:0] packet_sub1 [0:NUM_RATES-1];
  wire [55:0] packet_sub2 [0:NUM_RATES-1];
  wire [55:0] packet_sub3 [0:NUM_RATES-1];
  wire [27:0] sample_phase [0:NUM_RATES-1];

  integer line_phase=0, line_number=0, line_count=0;
  integer last_acr_line [0:NUM_RATES-1];
  integer acr_count [0:NUM_RATES-1];
  integer info_count [0:NUM_RATES-1];
  integer avi_count [0:NUM_RATES-1];
  integer interval_count [0:NUM_RATES-1];
  longint unsigned interval_lines [0:NUM_RATES-1];
  integer sample_due_count [0:NUM_RATES-1];
  logic [27:0] phase_start [0:NUM_RATES-1];
  integer cycles, error_abs, r;
  longint unsigned expected_samples;
  longint unsigned expected_term, actual_term, tolerance_term;

  covergroup profile_rate_matrix_cg with function sample(input integer mode_id,
                                                         input integer rate_id);
    mode_cp: coverpoint mode_id {
      bins vga480={0}; bins hd720={1}; bins hd1080p30={2}; bins hd1080p60={3};
    }
    rate_cp: coverpoint rate_id {
      bins fs32={0}; bins fs44_1={1}; bins fs48={2}; bins fs96={3}; bins fs192={4};
      bins fs88_2={5}; bins fs176_4={6};
    }
    mode_x_rate: cross mode_cp,rate_cp;
  endgroup
  profile_rate_matrix_cg profile_rate_cov = new();

  always #5 pixel_clk=~pixel_clk;
  always #3 audio_pcm_clk=~audio_pcm_clk;

  function automatic integer sample_rate_hz(input integer rate_id);
    case (rate_id)
      0: sample_rate_hz=32_000;
      1: sample_rate_hz=44_100;
      2: sample_rate_hz=48_000;
      3: sample_rate_hz=96_000;
      5: sample_rate_hz=88_200;
      6: sample_rate_hz=176_400;
      default: sample_rate_hz=192_000;
    endcase
  endfunction

  function automatic integer acr_n_value(input integer rate_id);
    case (rate_id)
      0: acr_n_value=4_096;
      1: acr_n_value=6_272;
      2: acr_n_value=6_144;
      3: acr_n_value=12_288;
      5: acr_n_value=12_544;
      6: acr_n_value=25_088;
      default: acr_n_value=24_576;
    endcase
  endfunction

  generate
    for (genvar rate_index=0; rate_index<NUM_RATES; rate_index=rate_index+1) begin : g_rate
      localparam integer RATE_HZ =
          (rate_index==0) ? 32_000 :
          (rate_index==1) ? 44_100 :
          (rate_index==2) ? 48_000 :
          (rate_index==3) ? 96_000 :
          (rate_index==5) ? 88_200 :
          (rate_index==6) ? 176_400 : 192_000;
      hdmi_pcm_rate_probe #(.AUDIO_RATE_HZ(RATE_HZ)) profile (
        .pixel_clk(pixel_clk), .audio_pcm_clk(audio_pcm_clk),
        .pixel_clock_hz(pixel_clock_hz), .h_total(h_total), .video_vic(video_vic),
        .resetn(resetn), .hdmi_mode_active(hdmi_mode_active), .vsync(vsync),
        .line_prepare(line_prepare), .audio_pcm_tdata(audio_pcm_tdata),
        .audio_pcm_tvalid(audio_pcm_tvalid), .hdmi_audio_enable(hdmi_audio_enable),
        .packet_ready(packet_ready), .pcm_tready(pcm_tready[rate_index]),
        .packet_valid(packet_valid[rate_index]), .packet_cancel(packet_cancel[rate_index]),
        .packet_cancel_link(packet_cancel_link[rate_index]),
        .packet_header(packet_header[rate_index]), .packet_sub0(packet_sub0[rate_index]),
        .packet_sub1(packet_sub1[rate_index]), .packet_sub2(packet_sub2[rate_index]),
        .packet_sub3(packet_sub3[rate_index]),
        .audio_underflow(audio_underflow[rate_index]), .audio_overflow(audio_overflow[rate_index]),
        .sample_due(sample_due[rate_index]), .sample_phase(sample_phase[rate_index]),
        .pixel_audio_enable(pixel_audio_enable[rate_index]),
        .rd_flush_pending(rd_flush_pending[rate_index]),
        .profile_params_changed(profile_params_changed[rate_index])
      );
    end
  endgenerate

  always @(negedge pixel_clk) begin
    if (!resetn || !linegen_enable) begin
      line_prepare=1'b0;
      vsync=1'b0;
      line_phase=0;
    end else if (line_phase==0) begin
      line_prepare=1'b1;
      vsync=((line_number % 5)==0);
      line_number=line_number+1;
      line_count=line_count+1;
      line_phase=1;
    end else begin
      line_prepare=1'b0;
      vsync=1'b0;
      if (line_phase >= h_total-1) line_phase=0;
      else line_phase=line_phase+1;
    end
  end

  function automatic longint unsigned expected_sample_due(input integer cycles_in,
      input integer sample_rate, input logic [31:0] pclk, input logic [27:0] phase_start_in);
    expected_sample_due = (64'(cycles_in) * 64'(sample_rate) + 64'(phase_start_in)) / 64'(pclk);
  endfunction

  function automatic logic [19:0] expected_cts(input logic [31:0] pclk,
      input integer sample_rate, input integer n_value);
    logic [63:0] denominator, numerator;
    begin
      denominator=64'd128*64'(sample_rate);
      numerator=64'(pclk)*64'(n_value)+(denominator/2);
      expected_cts=20'(numerator/denominator);
    end
  endfunction

  task automatic fail(input string message);
    $fatal(1,"%s",message);
  endtask

  task automatic check_acr_payload(input logic [55:0] payload,
      input logic [31:0] pclk, input integer rate_id, input string label);
    logic [19:0] cts;
    integer rate_hz, n_value;
    begin
      rate_hz=sample_rate_hz(rate_id);
      n_value=acr_n_value(rate_id);
      cts=expected_cts(pclk,rate_hz,n_value);
      // The VGA MMCM ratio is 1485000000/59 Hz. Derive the expected
      // increment from successive exact cumulative totals, not rounded Hz.
      if (video_vic == 8'd1) begin
        longint unsigned total, divisor;
        divisor = 64'd59 * 128 * rate_hz;
        total = 64'd1485000000 * n_value;
        cts = 20'(((acr_count[rate_id]+1)*total)/divisor -
                  (acr_count[rate_id]*total)/divisor);
      end
      if (payload[7:0]!==8'h00 || payload[15:8]!=={4'b0000,cts[19:16]} ||
          payload[23:16]!==cts[15:8] || payload[31:24]!==cts[7:0] ||
          payload[39:32]!=={4'b0000,4'(n_value[19:16])} ||
          payload[47:40]!==n_value[15:8] || payload[55:48]!==n_value[7:0])
        $fatal(1,"%s N/CTS payload mismatch: got=%h expected CTS=%h N=%h",
               label,payload,cts,20'(n_value));
    end
  endtask

  task automatic record_acr(input integer rate_id, input string label);
    integer packet_rate, interval_min, interval_max, denominator, delta;
    begin
      check_acr_payload(packet_sub0[rate_id],pixel_clock_hz,rate_id,
                        {label," ",sample_rate_hz(rate_id)/1000,"k"});
      if (packet_sub1[rate_id]!==packet_sub0[rate_id] ||
          packet_sub2[rate_id]!==packet_sub0[rate_id] ||
          packet_sub3[rate_id]!==packet_sub0[rate_id])
        $fatal(1,"%s rate-id %0d ACR subpackets differ",label,rate_id);
      packet_rate=(128*sample_rate_hz(rate_id))/acr_n_value(rate_id);
      denominator=packet_rate*integer'(h_total);
      interval_min=integer'(pixel_clock_hz)/denominator;
      interval_max=(integer'(pixel_clock_hz)+denominator-1)/denominator;
      if (last_acr_line[rate_id]>=0) begin
        delta=line_count-last_acr_line[rate_id];
        if (delta<interval_min || delta>interval_max)
          $fatal(1,"%s rate-id %0d ACR interval %0d outside %0d..%0d",
                 label,rate_id,delta,interval_min,interval_max);
        interval_count[rate_id]=interval_count[rate_id]+1;
        interval_lines[rate_id]=interval_lines[rate_id]+delta;
      end
      last_acr_line[rate_id]=line_count;
      acr_count[rate_id]=acr_count[rate_id]+1;
    end
  endtask

  task automatic check_infoframe(input integer rate_id, input string label);
    logic [7:0] checksum;
    logic [55:0] packets [0:3];
    begin
      packets[0]=packet_sub0[rate_id]; packets[1]=packet_sub1[rate_id];
      packets[2]=packet_sub2[rate_id]; packets[3]=packet_sub3[rate_id];
      if (packet_header[rate_id][15:8]!==8'h01 ||
          packet_header[rate_id][23:16]!==8'h0A ||
          packets[0][23:16]!==8'h00 || packets[0][15:8]!==8'h01 ||
          packets[0][7:0]!==8'h70)
        $fatal(1,"%s rate-id %0d Audio InfoFrame mismatch",label,rate_id);
      checksum=packet_header[rate_id][7:0] + packet_header[rate_id][15:8] +
               packet_header[rate_id][23:16];
      for (integer b=0; b<28; b=b+1)
        checksum=checksum + packets[b/7][(b%7)*8 +: 8];
      if (checksum!==8'h00 || packets[1]!==56'd0 ||
          packets[2]!==56'd0 || packets[3]!==56'd0)
        $fatal(1,"%s rate-id %0d Audio InfoFrame checksum/reserved bytes mismatch",
               label,rate_id);
      info_count[rate_id]=info_count[rate_id]+1;
    end
  endtask

  always @(posedge pixel_clk) begin
    if (resetn && linegen_enable) begin
      if (sample_observe) begin
        for (integer rate=0; rate<NUM_RATES; rate=rate+1)
          if (sample_due[rate])
            sample_due_count[rate]=sample_due_count[rate]+1;
      end
      for (integer rate=0; rate<NUM_RATES; rate=rate+1) begin
        if (packet_valid[rate] && packet_header[rate][7:0]==8'h01)
          record_acr(rate,"active timing");
        if (packet_valid[rate] && packet_header[rate][7:0]==8'h84)
          check_infoframe(rate,"active timing");
        if (packet_valid[rate] && packet_header[rate][7:0]==8'h82) begin
          if (packet_sub0[rate][39:32]!==video_vic ||
              packet_sub0[rate][23:16]!==((video_vic==8'd1)?8'h18:8'h28))
            $fatal(1,"AVI VIC/aspect mismatch: rate-id=%0d vic=%0d PB2=%02h PB4=%02h",
                   rate,video_vic,packet_sub0[rate][23:16],packet_sub0[rate][39:32]);
          avi_count[rate]=avi_count[rate]+1;
        end
      end
    end
  end

  task automatic run_mode(input integer mode_id, input logic [31:0] pclk,
      input logic [31:0] htotal, input logic [7:0] vic, input string label);
    longint unsigned expected_term_local, actual_term_local, tolerance_local;
    integer packet_rate, denominator, rate_hz;
    begin
      // Stop audio/packet collection while switching the two timing values.
      @(negedge pixel_clk); linegen_enable=1'b0; sample_observe=1'b0; hdmi_audio_enable=1'b0;
      repeat(8) @(posedge pixel_clk);
      @(negedge pixel_clk); pixel_clock_hz=pclk; h_total=htotal; video_vic=vic;
      repeat(8) @(posedge pixel_clk);
      if (profile_params_changed !== '0)
        fail({label," profile inputs did not settle in pixel domain"});

      @(negedge pixel_clk); hdmi_audio_enable=1'b1;
      cycles=0;
      while (((pixel_audio_enable & ~rd_flush_pending) !== {NUM_RATES{1'b1}}) && cycles<30) begin
        @(posedge pixel_clk); cycles=cycles+1;
      end
      if (cycles>=30) fail({label," audio enable/flush did not settle"});
      repeat(4) @(posedge pixel_clk);

      line_count=0; line_number=0; line_phase=0;
      for (integer rate=0; rate<NUM_RATES; rate=rate+1) begin
        last_acr_line[rate]=-1;
        acr_count[rate]=0; info_count[rate]=0; avi_count[rate]=0;
        interval_count[rate]=0; interval_lines[rate]=0;
        sample_due_count[rate]=0;
      end

      // The phase start term makes the exact count independent of the enable edge.
      @(negedge pixel_clk);
      for (integer rate=0; rate<NUM_RATES; rate=rate+1)
        phase_start[rate]=sample_phase[rate];
      sample_observe=1'b1; linegen_enable=1'b1;
      repeat(SAMPLE_PHASE_TEST_CYCLES) @(posedge pixel_clk);
      @(negedge pixel_clk); sample_observe=1'b0; linegen_enable=1'b0;

      for (integer rate=0; rate<NUM_RATES; rate=rate+1) begin
        expected_samples=expected_sample_due(SAMPLE_PHASE_TEST_CYCLES,
                            sample_rate_hz(rate),pclk,phase_start[rate]);
        if (sample_due_count[rate]!==expected_samples)
          $fatal(1,"%s rate-id %0d sample cadence mismatch got=%0d expected=%0d phase=%0d",
                 label,rate,sample_due_count[rate],expected_samples,phase_start[rate]);
        if (acr_count[rate]<5 || interval_count[rate]<4)
          $fatal(1,"%s rate-id %0d did not cover four ACR line intervals: packets=%0d intervals=%0d",
                 label,rate,acr_count[rate],interval_count[rate]);
        if (info_count[rate]==0 || avi_count[rate]==0)
          $fatal(1,"%s rate-id %0d missing Audio InfoFrame or AVI profile",label,rate);

        packet_rate=(128*sample_rate_hz(rate))/acr_n_value(rate);
        denominator=packet_rate*integer'(htotal);
        expected_term_local=64'(interval_count[rate])*64'(pclk);
        actual_term_local=interval_lines[rate]*64'(packet_rate)*64'(htotal);
        tolerance_local=64'(denominator);
        error_abs=(actual_term_local>expected_term_local) ?
          integer'(actual_term_local-expected_term_local) : integer'(expected_term_local-actual_term_local);
        if (error_abs>tolerance_local)
          $fatal(1,"%s rate-id %0d ACR long-term line cadence mismatch: error=%0d tolerance=%0d",
                 label,rate,error_abs,tolerance_local);
        profile_rate_cov.sample(mode_id,rate);
      end
      $display("PROFILE_PASS: %s pclk=%0d htotal=%0d ACR packets=%0d/%0d/%0d/%0d/%0d/%0d/%0d",
               label,pclk,htotal,acr_count[0],acr_count[1],acr_count[2],acr_count[3],acr_count[4],acr_count[5],acr_count[6]);
    end
  endtask

  initial begin
    for (integer rate=0; rate<NUM_RATES; rate=rate+1) begin
      last_acr_line[rate]=-1;
      acr_count[rate]=0; info_count[rate]=0; avi_count[rate]=0;
      interval_count[rate]=0; interval_lines[rate]=0; sample_due_count[rate]=0;
    end
    repeat(6) @(posedge pixel_clk);
    @(negedge pixel_clk); resetn=1; hdmi_audio_enable=1;
    repeat(12) @(posedge pixel_clk);
    run_mode(0,32'd25_169_492,32'd800,8'd1,"VGA 480p VIC1");
    run_mode(1,32'd74_250_000,32'd1650,8'd4,"720p60 VIC4");
    run_mode(2,32'd74_250_000,32'd2200,8'd34,"1080p30 VIC34");
    run_mode(3,32'd148_500_000,32'd2200,8'd16,"1080p60 VIC16");

    @(posedge pixel_clk); hdmi_mode_active=1'b0;
    repeat(8) @(posedge pixel_clk);
    if (packet_cancel_link !== {NUM_RATES{1'b1}})
      fail("DVI switch did not request cancellation in all sample-rate profiles");
    if (packet_valid !== '0)
      fail("DVI mode offered HDMI packets in a sample-rate profile");
    if (pcm_tready !== {NUM_RATES{1'b1}})
      fail("PCM TREADY did not release when DVI disabled audio");
    if (profile_rate_cov.get_inst_coverage()<100.0)
      fail($sformatf("profile/sample-rate cross coverage incomplete: %0.2f%%",
                     profile_rate_cov.get_inst_coverage()));

    $display("FUNCTIONAL_COVERAGE_PASS: 4 video profiles x 7 PCM rates=28/28 bins");
    $display("TEST_PASS: hdmi_pcm_profile_rates, VGA/720p60/1080p30/1080p60 x 32/44.1/48/88.2/96/176.4/192 kHz");
    $finish;
  end
endmodule

module hdmi_pcm_rate_probe #(
  parameter integer AUDIO_RATE_HZ = 48_000
) (
  input logic pixel_clk, audio_pcm_clk,
  input logic [31:0] pixel_clock_hz, h_total,
  input logic [7:0] video_vic,
  input logic resetn, hdmi_mode_active, vsync, line_prepare,
  input logic [47:0] audio_pcm_tdata,
  input logic audio_pcm_tvalid, hdmi_audio_enable, packet_ready,
  output logic pcm_tready, packet_valid, packet_cancel, packet_cancel_link,
  output logic [23:0] packet_header,
  output logic [55:0] packet_sub0, packet_sub1, packet_sub2, packet_sub3,
  output logic audio_underflow, audio_overflow, sample_due,
  output logic [27:0] sample_phase,
  output logic pixel_audio_enable, rd_flush_pending, profile_params_changed
);
  logic source_unused_second_window;
  logic source_unused_packet_cancel;
  logic source_unused_packet_cancel_link;

  hdmi_pcm_packet_source #(
    .ENABLE_HDMI_AUDIO(1'b1), .AUDIO_SAMPLE_RATE_HZ(AUDIO_RATE_HZ),
    .FIFO_ADDR_WIDTH(3), .USE_VIDEO_PROFILE_CLOCKS(1'b1)
  ) source (
    .pixel_clk(pixel_clk), .audio_pcm_clk(audio_pcm_clk),
    .pixel_clock_hz(pixel_clock_hz), .h_total(h_total), .video_vic(video_vic),
    .pixel_aresetn(resetn), .audio_pcm_aresetn(resetn),
    .hdmi_mode_active(hdmi_mode_active), .vsync(vsync),
    .line_prepare(line_prepare), .second_slot_window(line_prepare),
    .packet_active(1'b0), .packet_island_committed(packet_valid && packet_ready),
    .audio_pcm_tdata(audio_pcm_tdata),
    .audio_pcm_tvalid(audio_pcm_tvalid), .audio_pcm_tready(pcm_tready),
    .hdmi_audio_enable(hdmi_audio_enable), .audio_mute(1'b0),
    .audio_gain_q15(17'd32768), .packet_ready(packet_ready),
    .packet_valid(packet_valid), .packet_cancel(packet_cancel),
    .packet_cancel_link(packet_cancel_link), .packet_header(packet_header),
    .packet_sub0(packet_sub0), .packet_sub1(packet_sub1),
    .packet_sub2(packet_sub2), .packet_sub3(packet_sub3),
    .audio_underflow_event(audio_underflow), .audio_overflow_event(audio_overflow)
  );
  assign sample_due=source.g_hdmi_audio_enabled.sample_due;
  assign sample_phase=source.g_hdmi_audio_enabled.sample_phase;
  assign pixel_audio_enable=source.g_hdmi_audio_enabled.pixel_audio_enable;
  assign rd_flush_pending=source.g_hdmi_audio_enabled.rd_flush_pending;
  assign profile_params_changed=source.g_hdmi_audio_enabled.profile_params_changed;
endmodule
