set root [file normalize [file join [file dirname [info script]] ..]]
set hdl $root/ip/video_pipeline_1_0/hdl
if {[lindex $argv 0] eq "refine"} {
  open_checkpoint [lindex $argv 1]
  set target_clks [get_clocks *]
  set_clock_uncertainty -setup 0.85 $target_clks
  set_clock_uncertainty -hold 0.30 $target_clks
  phys_opt_design -directive AggressiveExplore
} else {
set_part xc7z020clg400-1
set_param general.maxThreads 8
read_verilog -sv $hdl/evip_modes.sv
read_verilog -sv [lsearch -all -inline -not -exact [glob $hdl/*.sv] $hdl/evip_modes.sv]
set variant [lindex $argv 0]
set ycc [expr {$variant eq "ycc"}]
set audio_hz 48000
if {$variant eq "audio"} {
  set audio_hz [lindex $argv 1]
  if {$audio_hz ni {32000 44100 48000 88200 96000 176400 192000}} {error "Invalid sample rate"}
}
if {$variant eq "sd"} {read_verilog -sv $root/tools/evip_ddc_reader.sv}
set ref [expr {$variant in {cea_sd cea_hd colors dense stress}}]
set colors [expr {$variant eq "colors"}]
set hd50 [expr {$variant eq "cea_hd"}]
set defines {}
if {$variant eq "sd"} {set defines [list -verilog_define EVIP_DDC_PROBE]}
if {$ref} {
  if {$variant eq "stress"} {read_verilog -sv $root/tools/evip_stimulus.sv}
  read_verilog -sv $root/tools/evip_reference.sv
  set defines [list -verilog_define EVIP_REFERENCE]
}
read_verilog -sv $root/tools/evip_dual.sv
read_xdc $root/tools/evip_loopback.xdc
if {$variant eq "dense"} {lappend defines -verilog_define EVIP_DENSE}
if {$variant eq "stress"} {lappend defines -verilog_define EVIP_STRESS}
set sd [expr {$variant in {sd cea_sd colors dense stress}}]
synth_design -top evip_loopback -part xc7z020clg400-1 -flatten_hierarchy rebuilt -generic [list SD_DVI=$sd REFERENCE=$ref HD50=$hd50 AUDIO_HZ=$audio_hz YCC_TEST=$ycc COLORS=$colors] {*}$defines
# Time the shared logic at the highest pixel rate.
if {!$sd} {
  if {!$hd50} {
    set ref_sync [get_cells -hier -regexp {.*clocks/(sd|vga)_select_meta_reg\[0\]}]
    if {[llength $ref_sync]!=2} {error "Missing reference control synchronizers"}
    set_max_delay -datapath_only 8 -from [get_cells -hier -filter {NAME =~ *clocks/sd_selected_reg*}] -to $ref_sync
  }
  set hd_root [get_clocks -of_objects [get_pins main_source.clocks/serializer_mmcm/CLKIN2]]
  if {[llength $hd_root] != 1} {error "Non-unique HD reference"}
  set hd_name [get_property NAME $hd_root]
  foreach {buf channel} {logic_pixel_buffer 2 u_serdes_bufr 1 u_tmds_bufio 0} {
    set raw [get_pins main_source.clocks/serializer_mmcm/CLKOUT$channel]
    set master [get_clocks -of_objects $raw -filter "MASTER_CLOCK == $hd_name"]
    if {[llength $master] != 1} {error "Missing HD clock at $raw"}
    create_generated_clock -name loop_$buf -source [get_pins main_source.clocks/$buf/I] \
      -add -master_clock $master -multiply_by [expr {$hd50?4:8}] [get_pins main_source.clocks/$buf/O]
  }
}
if {!$sd} {
  set groups [list -group [get_clocks loop_*]]
  foreach root_clock [get_clocks -of_objects [get_pins main_source.clocks/serializer_mmcm/CLKIN*]] {
    set root_name [get_property NAME $root_clock]
    set derived [get_clocks -of_objects [get_pins main_source.clocks/serializer_mmcm/CLKOUT*] -filter "MASTER_CLOCK == $root_name"]
    if {[llength $derived]} {lappend groups -group $derived}
  }
  set_clock_groups -physically_exclusive {*}$groups
  source $root/tools/evip_bufr_modes.tcl
  foreach {buf scale} {logic_pixel_buffer 1 u_serdes_bufr 1 u_tmds_bufio 5} {
    set period [get_property PERIOD [get_clocks loop_$buf]]
    if {abs($period - ($hd50?2000.0:1000.0)/148.5/$scale)>0.002} {
      error "Unexpected $buf period $period"
    }
  }
}
create_clock -name ps_pcm -period 27.692 [get_pins {pcm_buf/O}]
create_clock -name diag_scan -period 30 [get_pins user3/DRCK]
set rx_clk [get_clocks -of_objects [get_pins phy/global_pixel/O]]
set ctrl_clk [get_clocks -of_objects [get_pins ba/O]]
set read_clk [get_clocks -of_objects [get_pins read_buf/O]]
if {$variant eq "sd"} {
  set_property -dict {PACKAGE_PIN G17 IOSTANDARD LVCMOS33} [get_ports tx_scl]
  set_property -dict {PACKAGE_PIN G18 IOSTANDARD LVCMOS33} [get_ports tx_sda]
  create_clock -period 30 -name scan_ddc [get_pins reader/user3/DRCK]
  set_max_delay -datapath_only 12 -from $ctrl_clk -to [get_clocks scan_ddc]
}
set_max_delay -datapath_only 8 -from [get_clocks scan_mode] -to $ctrl_clk
foreach domain [list $ctrl_clk $read_clk $rx_clk] {
  set_max_delay -datapath_only 8 -from [get_clocks scan_data] -to $domain
  set_max_delay -datapath_only 12 -from $domain -to [get_clocks scan_data]
}
set_max_delay -datapath_only 6.0 -from $read_clk -to $rx_clk
set_max_delay -datapath_only 6.0 -from $rx_clk -to $read_clk
if {$sd} {
  set tx_pix_clks [get_clocks -of_objects [get_pins sd_source.pixel_buf/O]]
} else {
  set tx_pix_clks [get_clocks -of_objects [get_pins main_source.clocks/logic_pixel_buffer/O]]
}
set ps_pcm_clk [get_clocks ps_pcm]
# Bound all asynchronous PL-to-PL and PS-to-PL datapath crossings explicitly instead of overriding with set_clock_groups.
foreach pair [list \
    [list $ctrl_clk $rx_clk] [list $rx_clk $ctrl_clk] \
    [list $ctrl_clk $tx_pix_clks] [list $tx_pix_clks $ctrl_clk] \
    [list $ps_pcm_clk $ctrl_clk] [list $ctrl_clk $ps_pcm_clk] \
    [list $ps_pcm_clk $tx_pix_clks] [list $tx_pix_clks $ps_pcm_clk] \
    [list $read_clk $ctrl_clk] [list $ctrl_clk $read_clk]] {
  lassign $pair from to
  set_max_delay -datapath_only 8.0 -from $from -to $to
}
set_max_delay -datapath_only 8 -from [get_clocks diag_scan] -to $ctrl_clk
set_max_delay -datapath_only 8 -from $ctrl_clk -to [get_clocks diag_scan]
# Bound Gray-coded PS-to-PL tick, sample_count, RX sample count, and mode synchronizer bus skew.
set_bus_skew 5 -from [get_cells -hier -filter {NAME =~ ticks_gray_reg*}] -to [get_cells -hier -filter {NAME =~ tgray1_reg*}]
set_bus_skew 5 -from [get_cells -hier -filter {NAME =~ gray_reg*}] -to [get_cells -hier -filter {NAME =~ gray1_reg*}]
set_bus_skew 5 -from [get_cells -hier -filter {NAME =~ sample_gray_reg*}] -to [get_cells -hier -filter {NAME =~ rx_gray1_reg*}]
set_bus_skew 5 -from [get_cells -hier -filter {NAME =~ frames_gray_reg*}] -to [get_cells -hier -filter {NAME =~ frame_gray1_reg*}]
set_bus_skew 5 -from [get_cells -hier -filter {NAME =~ applied_reg*}] -to [get_cells -hier -filter {NAME =~ check_meta_reg*}]
set_false_path -to [get_pins -quiet -of_objects [get_cells -hier -filter {ASYNC_REG == TRUE}] -filter {REF_PIN_NAME == CLR || REF_PIN_NAME == PRE}]
foreach fifo {video_fifo audio_fifo} {
  foreach dir {wr rd} {
    set prefix "*$fifo/*gen_cdc_pntr.${dir}_pntr_cdc_inst/"
    set_bus_skew 4 -from [get_cells -hier -filter "NAME =~ ${prefix}src_gray_ff_reg*"] -to [get_cells -hier -filter "NAME =~ ${prefix}dest_graysync_ff_reg*"]
  }
}
if {!$sd && !$ref} {
 foreach {dir side} {wr r rd w} {
  set_bus_skew 5 -from [get_cells -hier -filter "NAME =~ *u_audio_fifo/${dir}_gray_reg*"] -to [get_cells -hier -filter "NAME =~ *u_audio_fifo/${dir}_gray_${side}sync1_reg*"]
 }
}
set_bus_skew 5 -from [get_cells -hier -filter {NAME =~ *phy/gray_reg*}] -to [get_cells -hier -filter {NAME =~ *phy/meta_reg*}]
report_utilization -file usage.rpt
write_checkpoint -force synth.dcp
opt_design
if {[get_msg_config -severity {CRITICAL WARNING} -count]} {error "Critical warnings before placement"}
set target_clks [get_clocks *]
set_clock_uncertainty -setup 0.85 $target_clks
place_design -directive Explore
set_clock_uncertainty -hold 0.30 $target_clks
phys_opt_design -directive AggressiveExplore
route_design -directive Explore
}
set_clock_uncertainty -setup 0 $target_clks
set_clock_uncertainty -hold 0 $target_clks
for {set polish 0} {$polish < 2} {incr polish} {
  set cur_wns [get_property SLACK [get_timing_paths -max_paths 1 -setup]]
  set cur_whs [get_property SLACK [get_timing_paths -max_paths 1 -hold]]
  if {$cur_wns >= 0.500 && $cur_whs >= 0.200} {break}
  set_clock_uncertainty -setup 0.70 $target_clks
  set_clock_uncertainty -hold 0.25 $target_clks
  phys_opt_design -directive AggressiveExplore
  route_design -directive AggressiveExplore
  set_clock_uncertainty -setup 0 $target_clks
  set_clock_uncertainty -hold 0 $target_clks
}
report_timing_summary -file timing.rpt
check_timing -verbose -file coverage.rpt
report_pulse_width -all_violators -limit 1000 -file full_pulse.rpt
report_utilization -file routed_area.rpt
report_route_status -file route.rpt
report_timing -nworst 1 -max_paths 100 -file critical.rpt
report_clock_utilization -file clocks.rpt
report_bus_skew -file skew.rpt
report_cdc -details -file cdc.rpt
write_checkpoint -force loop.dcp
write_bitstream -force loop.bit
report_power -file power.rpt
