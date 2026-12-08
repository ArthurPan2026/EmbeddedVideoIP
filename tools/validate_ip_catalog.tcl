if {$argc != 3} {
  error "Usage: validate_ip_catalog.tcl REPOSITORY_ROOT IP_REPOSITORY VALIDATION_OUTPUT"
}
set repo_root [file normalize [lindex $argv 0]]
set ip_repo [file normalize [lindex $argv 1]]
set validation_dir [file normalize [lindex $argv 2]]
set component_file [file join $ip_repo panfpga embedded_video_ip component.xml]
set component_fd [open $component_file r]
set component_text [read $component_fd]
close $component_fd
if {[string first {https://github.com/ArthurPan2026/EmbeddedVideoIP} $component_text] < 0} {
  error "EmbeddedVideoIP Documentation view does not link to its GitHub repository"
}
if {[string first {xilinx_documentation_view_fileset} $component_text] < 0} {
  error "EmbeddedVideoIP IP-XACT has no Documentation view file set"
}
file mkdir [file dirname $validation_dir]
create_project -force embedded_video_ip_catalog_validation $validation_dir -part xc7z020clg400-1
set_property ip_repo_paths [list $ip_repo] [current_project]
update_ip_catalog
set_msg_config -id {BD 41-1356} -new_severity INFO
set definitions [get_ipdefs -all panfpga.org:video:embedded_video_ip:2.0]
if {[llength $definitions] != 1} {
  error "Catalog must contain exactly one EmbeddedVideoIP 2.0 definition"
}
create_bd_design embedded_video_ip_catalog_validation
create_bd_cell -type ip -vlnv panfpga.org:video:embedded_video_ip:2.0 embedded_video_ip_0
set cell [get_bd_cells embedded_video_ip_0]

if {[get_property CONFIG.DVI_ONLY $cell] ne "0" ||
    [get_property CONFIG.ENABLE_HDMI_AUDIO $cell] ne "1" ||
    [get_property CONFIG.AUDIO_SAMPLE_RATE_HZ $cell] ne "48000"} {
  error "HDMI-capable defaults must include HDMI audio and disable DVI-only"
}

foreach name {s_axi s_axis_video tmds_tx} {
  set intf [get_bd_intf_pins -quiet $cell/$name]
  if {[llength $intf] != 1} { error "Missing required EmbeddedVideoIP 2.0 interface: $name" }
  make_bd_intf_pins_external $intf
}
foreach name {aclk aresetn hdmi_ref_clk} {
  set pin [get_bd_pins -quiet $cell/$name]
  if {[llength $pin] != 1} { error "Missing required EmbeddedVideoIP 2.0 port: $name" }
  make_bd_pins_external $pin
}
foreach forbidden {s_axis_vdma s_axis_hls bram_en bram_addr bram_dout bram_busy bram_frame_done ENABLE_SCALER SOURCE_SELECT_MODE FIXED_SOURCE FIXED_FORMAT MAX_SCALER_INPUT_WIDTH} {
  if {[llength [get_bd_pins -quiet $cell/$forbidden]] > 0 ||
      [llength [get_bd_intf_pins -quiet $cell/$forbidden]] > 0} {
    error "Removed source/scaler interface is still present: $forbidden"
  }
}

set masks {}
set primary_states 0
for {set state 0} {$state < 8} {incr state} {
  set enable_720 [expr {($state & 1) ? 1 : 0}]
  set enable_1080p30 [expr {($state & 2) ? 1 : 0}]
  set enable_1080p60 [expr {($state & 4) ? 1 : 0}]
  set expected_mask [expr {1 | ($enable_720 << 1) |
                           ($enable_1080p30 << 2) | ($enable_1080p60 << 3)}]
  set expected_width [expr {($expected_mask & 12) ? 1920 : (($expected_mask & 2) ? 1280 : 640)}]
  set expected_height [expr {($expected_mask & 12) ? 1080 : (($expected_mask & 2) ? 720 : 480)}]
  lappend masks $expected_mask
  foreach dvi {0 1} {
    foreach audio {0 1} {
      incr primary_states
      set_property -dict [list \
        CONFIG.ENABLE_720P60 $enable_720 \
        CONFIG.ENABLE_1080P30 $enable_1080p30 \
        CONFIG.ENABLE_1080P60 $enable_1080p60 \
        CONFIG.DVI_ONLY $dvi \
        CONFIG.ENABLE_HDMI_AUDIO $audio] $cell

      if {[get_property CONFIG.MAX_INPUT_WIDTH $cell] ne "$expected_width" ||
          [get_property CONFIG.MAX_INPUT_HEIGHT $cell] ne "$expected_height"} {
        error "XGUI mode capability derivation failed state=$state dvi=$dvi audio=$audio"
      }
      if {[get_property CONFIG.DVI_ONLY $cell] ne "$dvi" ||
          [get_property CONFIG.ENABLE_HDMI_AUDIO $cell] ne "$audio"} {
        error "XGUI DVI/audio capability selection failed state=$state dvi=$dvi audio=$audio"
      }
      set expected_audio [expr {$audio && !$dvi}]
      set audio_axis [get_bd_intf_pins -quiet $cell/s_axis_audio_pcm]
      set audio_clock [get_bd_pins -quiet $cell/audio_pcm_clk]
      if {$expected_audio &&
          ([llength $audio_axis] != 1 || [llength $audio_clock] != 1)} {
        error "HDMI audio interfaces should be present state=$state dvi=$dvi audio=$audio"
      }
      if {!$expected_audio &&
          ([llength $audio_axis] != 0 || [llength $audio_clock] != 0)} {
        error "Disabled HDMI audio interfaces should be hidden state=$state dvi=$dvi audio=$audio"
      }
    }
  }
}
if {[llength [lsort -unique $masks]] != 8 || $primary_states != 32} {
  error "The eight optional mode combinations did not produce distinct masks"
}

# Restore the HDMI-capable default, then expose audio as an optional consumer
# port for the example BD's final connectivity check.
set_property -dict [list CONFIG.DVI_ONLY {0} CONFIG.ENABLE_HDMI_AUDIO {1}] $cell
make_bd_intf_pins_external [get_bd_intf_pins $cell/s_axis_audio_pcm]
make_bd_pins_external [get_bd_pins $cell/audio_pcm_clk]
validate_bd_design

save_bd_design
set bd_file [get_files -quiet embedded_video_ip_catalog_validation.bd]
if {[llength $bd_file] != 1} { error "Catalog validation Block Design was not saved" }
if {[get_property VLNV $cell] ne "panfpga.org:video:embedded_video_ip:2.0"} {
  error "Composite IP VLNV does not match version 2.0"
}
puts "EMBEDDED_VIDEO_IP_CATALOG_PASS: panfpga.org:video:embedded_video_ip:2.0 mode_masks=8 mode_dvi_audio_states=$primary_states"
close_project
