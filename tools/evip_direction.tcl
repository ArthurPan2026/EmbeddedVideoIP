set profile [lindex $argv 0]
if {$profile ni {tx rx}} {error "Expected tx or rx"}
set root [file normalize [file join [file dirname [info script]] ..]]
set src [file normalize [lindex $argv 1]]
set rx [expr {$profile ne "tx"}]
if {[lindex $argv 3] eq "refine"} {
  open_checkpoint [lindex $argv 4]
  set targets [get_clocks *]
  set_clock_uncertainty -setup 0.85 $targets
  set_clock_uncertainty -hold 0.28 $targets
  phys_opt_design -directive AggressiveExplore
  report_clocks -file clocks.rpt
} else {
set_part xc7z020clg400-1
set_param general.maxThreads 4
set sources [glob $src/*.sv]
read_verilog -sv $src/evip_modes.sv
read_verilog -sv [lsearch -all -inline -not -exact $sources $src/evip_modes.sv]
read_verilog [glob $src/*.v]
if {!$rx && ![file exists $src/embedded_video_ip_video_out_video_out_0.v]} {
  set vendor [file normalize [lindex $argv 2]]
  foreach module {v_axi4s_vid_out_v4_0_vl_rfs.v embedded_video_ip_video_out_video_out_0.v} {
    if {![file isfile $vendor/$module]} {error "Missing packaged Video Out source $module"}
    read_verilog $vendor/$module
  }
}
set params [list DIRECTION=$rx ENABLE_HDMI_AUDIO=1 MAX_INPUT_WIDTH=1920 MAX_INPUT_HEIGHT=1080 SUPPORTED_VICS=511]
synth_design -mode out_of_context -top embedded_video_ip_top -part xc7z020clg400-1 -generic $params
write_checkpoint -force synthesized.dcp
create_clock -name aclk -period 10 [get_ports aclk]
if {$rx} {
  create_clock -name rx_axis -period 5 [get_ports rx_axis_clk]
  create_clock -name rx_ref -period 5 [get_ports rx_ref_clk]
  create_clock -name cable -period 6.734 [get_ports tmds_rx_clk_p]
  set pixel [get_clocks -of_objects [get_pins -hier -filter {NAME =~ *phy/global_pixel/O}]]
  foreach name {aclk rx_axis} {
    set_max_delay -datapath_only 6 -from $pixel -to [get_clocks $name]
    set_max_delay -datapath_only 6 -from [get_clocks $name] -to $pixel
  }
  set_false_path -to [get_pins -quiet -of_objects [get_cells -hier -filter {ASYNC_REG == TRUE}] -filter {REF_PIN_NAME == CLR || REF_PIN_NAME == PRE}]
} else {
  create_clock -name ref50 -period 20 [get_ports hdmi_ref_clk]
  create_clock -name audio -period 10 [get_ports audio_pcm_clk]
}
set constraints $root/ip/video_pipeline_1_0/constraints
if {$rx} {
  read_xdc $constraints/evip_rx_clocks.xdc
  # This OOC profile instantiates both FIFOs. Do not constrain absent
  # audio logic in users' audio-disabled packaged configurations.
  foreach {fifo bits} {video_fifo 11 audio_fifo 9} {
    foreach dir {wr rd} {
      set prefix "*$fifo/*gen_cdc_pntr.${dir}_pntr_cdc_inst/"
      set source_gray [get_cells -hier -filter "NAME =~ ${prefix}src_gray_ff_reg*"]
      set dest_gray [get_cells -hier -filter "NAME =~ ${prefix}dest_graysync_ff_reg*"]
      if {[llength $source_gray] != $bits || [llength $dest_gray] < $bits} {
        error "Incomplete Gray endpoints for $fifo $dir"
      }
      set_bus_skew 4 -from $source_gray -to $dest_gray
    }
  }
  foreach reg {gray meta} {
    if {[llength [get_cells -hier -filter "NAME =~ *phy/${reg}_reg*"]] != 18} {error "Missing RX $reg endpoints"}
  }
} else {
  read_xdc $constraints/embedded_video_ip_clocks.xdc
  if {[llength [get_clocks evip_*]] != 20} {error "Missing TX clocks"}
}
report_clocks -file clocks.rpt
if {[get_msg_config -severity {CRITICAL WARNING} -count]} {error "Critical warnings in synthesis or constraints"}
proc measure {stage} {
  report_utilization -file ${stage}_area.rpt
  report_timing_summary -file ${stage}_timing.rpt
}
measure synth
opt_design
set targets [get_clocks *]
set_clock_uncertainty -setup 0.85 $targets
place_design -directive Explore
set_clock_uncertainty -setup 0 $targets
measure placed
set_clock_uncertainty -setup 0.85 $targets
set_clock_uncertainty -hold 0.28 $targets
phys_opt_design
route_design
}
set_clock_uncertainty -setup 0 $targets
set_clock_uncertainty -hold 0 $targets
report_utilization -file routed_area.rpt
report_timing_summary -file routed_timing.rpt
report_pulse_width -all_violators -limit 1000 -file full_pulse.rpt
write_checkpoint -force routed.dcp
report_cdc -details -file cdc.rpt
report_bus_skew -file skew.rpt
if {$rx} {
  report_utilization -hierarchical -file routed-hier.rpt
  report_drc -file drc.rpt
  set skew_fd [open skew.rpt r]
  set measured [read $skew_fd]
  close $skew_fd
  if {[regexp {VIOLATED} $measured] || [regexp -all {Slack \(MET\)} $measured] < 5} {
    error "Review all five RX skew groups. Regenerate any legacy checkpoint without FIFO constraints."
  }
}
report_power -file power.rpt
report_route_status -file route.rpt
puts "EVIP_DIRECTION_DONE $profile"
