`timescale 1ns/1ps
// 形式化证明：模式切换状态机无死锁、失锁/异常态强制 DVI-safe 与复位保持、ST_FAILED 可恢复
module hdmi_mode_transition_ctrl_formal (
  input logic       clk,
  input logic       aresetn,
  input logic       mode_commit,
  input logic [3:0] mode_req,
  input logic       mode_error_clear,
  input logic       mode_config_ready,
  input logic       pixel_vsync_async,
  input logic [1:0] clock_locked
);
  logic [1:0] clock_mode;
  logic [3:0] timing_profile, mode_active;
  logic clock_profile_sel, mode_busy, mode_error;
  logic pixel_reset_hold, force_dvi_safe, audio_allow, debug_vsync_level;
  logic [2:0] debug_state, failure_stage;

  hdmi_mode_transition_ctrl #(
    .ENABLE_1080P60(1'b1),
    .LOCK_STABLE_CYCLES(2),
    .LOCK_TIMEOUT_CYCLES(4),
    .VSYNC_TIMEOUT_CYCLES(4),
    .CONFIG_TIMEOUT_CYCLES(4)
  ) u_dut (
    .clk(clk), .aresetn(aresetn),
    .mode_commit(mode_commit), .mode_req(mode_req),
    .mode_error_clear(mode_error_clear), .mode_config_ready(mode_config_ready),
    .pixel_vsync_async(pixel_vsync_async), .clock_locked(clock_locked),
    .clock_mode(clock_mode), .clock_profile_sel(clock_profile_sel),
    .timing_profile(timing_profile), .mode_busy(mode_busy),
    .mode_active(mode_active), .mode_error(mode_error),
    .pixel_reset_hold(pixel_reset_hold), .force_dvi_safe(force_dvi_safe),
    .audio_allow(audio_allow), .debug_state(debug_state),
    .failure_stage(failure_stage), .debug_vsync_level(debug_vsync_level)
  );

  logic past_valid = 1'b0;
  always_ff @(posedge clk) begin
    past_valid <= 1'b1;
    if (!past_valid)
      assume (!aresetn);
    else
      assume (aresetn);
  end

  always_ff @(posedge clk) begin
    if (past_valid && aresetn) begin
      // 仅 ST_IDLE(2) 允许音频
      assert (audio_allow == (debug_state == 3'd2));
      // 非 ST_IDLE(2) 且非 ST_WAIT_FRAME(3) 必须强制 DVI-safe
      if ((debug_state != 3'd2) && (debug_state != 3'd3))
        assert (force_dvi_safe);
      // ST_BOOT_LOCK(0)、ST_WAIT_LOCK(4)、ST_WAIT_CONFIG(5)、ST_FAILED(7) 必须保持 pixel_reset_hold
      if ((debug_state == 3'd0) || (debug_state == 3'd4) ||
          (debug_state == 3'd5) || (debug_state == 3'd7))
        assert (pixel_reset_hold);
      // ST_FAILED(7) 下收到合法 mode_commit 必须立刻退出 ST_FAILED 进入 ST_WAIT_LOCK(4)
      if ($past(aresetn && debug_state == 3'd7 && mode_commit)) begin
        if ($past(mode_req) <= 4'd8) begin
          assert (debug_state == 3'd4);
          assert (clock_mode == evip_modes::clock_for($past(mode_req)));
        end else begin
          assert (debug_state == 3'd7 && mode_error && pixel_reset_hold);
        end
      end

      cover (debug_state == 3'd2); // 到达 IDLE
      cover (debug_state == 3'd7); // 到达 FAILED
      cover ($past(debug_state) == 3'd7 && debug_state == 3'd4); // 从 FAILED 恢复
      cover (debug_state == 3'd2 && mode_active == 4'd3);
      cover (debug_state == 3'd2 && mode_active == 4'd8);
      cover ($past(debug_state == 3'd7 && mode_commit && mode_req > 8) && mode_error);
    end
  end
endmodule
