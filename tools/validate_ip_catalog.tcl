if {$argc != 3} {
  error "Usage: validate_ip_catalog.tcl REPOSITORY_ROOT IP_REPOSITORY VALIDATION_OUTPUT"
}
set repo_root [file normalize [lindex $argv 0]]
set ip_repo [file normalize [lindex $argv 1]]
set validation_dir [file normalize [lindex $argv 2]]
set component_file [file join $ip_repo ArthurPanFPGA embedded_video_ip component.xml]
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
set definitions [get_ipdefs -all ArthurPanFPGA:video:embedded_video_ip:3.0]
if {[llength $definitions] != 1} {
  error "Catalog must contain exactly one EmbeddedVideoIP 3.0 definition"
}
create_bd_design embedded_video_ip_catalog_validation
create_bd_cell -type ip -vlnv ArthurPanFPGA:video:embedded_video_ip:3.0 embedded_video_ip_0
set cell [get_bd_cells embedded_video_ip_0]

if {[get_property CONFIG.DVI_ONLY $cell] ne "0" ||
    [get_property CONFIG.ENABLE_HDMI_AUDIO $cell] ne "1" ||
    [get_property CONFIG.AUDIO_SAMPLE_RATE_HZ $cell] ne "48000"} {
  error "HDMI-capable defaults must include HDMI audio and disable DVI-only"
}

foreach name {s_axi s_axis_video tmds_tx} {
  set intf [get_bd_intf_pins -quiet $cell/$name]
  if {[llength $intf] != 1} { error "Missing required EmbeddedVideoIP 3.0 interface: $name" }
  make_bd_intf_pins_external $intf
}
foreach name {aclk aresetn hdmi_ref_clk} {
  set pin [get_bd_pins -quiet $cell/$name]
  if {[llength $pin] != 1} { error "Missing required EmbeddedVideoIP 3.0 port: $name" }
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
for {set state 0} {$state < 256} {incr state} {
  set expected_mask [expr {1 | ($state << 1)}]
  set expected_width 640
  set expected_height 480
  foreach bit {2 4 8 16 32 64 128 256} w {1280 1920 1920 720 720 720 720 1280} h {720 1080 1080 480 480 576 576 720} {
    if {$expected_mask & $bit} {
      set expected_width [expr {max($expected_width,$w)}]
      set expected_height [expr {max($expected_height,$h)}]
    }
  }
  lappend masks $expected_mask
  foreach dvi {0 1} {
    incr primary_states
    set_property -dict [list \
      CONFIG.SUPPORTED_VICS $expected_mask \
      CONFIG.DVI_ONLY $dvi] $cell

    if {[get_property CONFIG.MAX_INPUT_WIDTH $cell] ne "$expected_width" ||
        [get_property CONFIG.MAX_INPUT_HEIGHT $cell] ne "$expected_height"} {
      error "XGUI mode capability derivation failed state=$state dvi=$dvi"
    }
    if {[get_property CONFIG.DVI_ONLY $cell] ne "$dvi"} {
      error "XGUI DVI-only selection failed state=$state dvi=$dvi"
    }
    set expected_audio [expr {[get_property CONFIG.ENABLE_HDMI_AUDIO $cell] && !$dvi}]
    set audio_axis [get_bd_intf_pins -quiet $cell/s_axis_audio_pcm]
    set audio_clock [get_bd_pins -quiet $cell/audio_pcm_clk]
    if {$expected_audio &&
        ([llength $audio_axis] != 1 || [llength $audio_clock] != 1)} {
      error "HDMI audio interfaces should be present state=$state dvi=$dvi"
    }
    if {!$expected_audio &&
        ([llength $audio_axis] != 0 || [llength $audio_clock] != 0)} {
      error "Disabled HDMI audio interfaces should be hidden state=$state dvi=$dvi"
    }
  }
}
if {[llength [lsort -unique $masks]] != 256 || $primary_states != 512} {
  error "Incomplete mask coverage"
}

foreach {managed external tagged dvi} {0 0 0 0   0 1 0 0   1 0 0 0   1 0 1 0   1 1 1 1} {
  set_property -dict [list CONFIG.DVI_ONLY $dvi CONFIG.MANAGED_AUDIO $managed \
    CONFIG.EXTERNAL_AUDIO_REF $external CONFIG.AUDIO_TAGGED $tagged] $cell
  foreach name {audio_ref_ce audio_ref_valid audio_sync_req audio_sync_ack} {
    set want [expr {!$dvi && ($managed || ($external && $name eq "audio_ref_ce"))}]
    if {[llength [get_bd_pins -quiet $cell/$name]] != $want} {error "Incorrect pin $name managed=$managed external=$external dvi=$dvi"}
  }
  if {!$dvi} {
    set bits [get_property CONFIG.TUSER_WIDTH [get_bd_intf_pins $cell/s_axis_audio_pcm]]
    if {$bits ne [expr {$managed && $tagged ? 32 : 0}]} {error "Incorrect PCM TUSER width $bits managed=$managed tagged=$tagged"}
  }
}
set_property -dict [list CONFIG.MANAGED_AUDIO 0 CONFIG.AUDIO_TAGGED 0 CONFIG.EXTERNAL_AUDIO_REF 0] $cell
puts "EVIP_DYNAMIC_CATALOG_PASS"

# Restore the HDMI-capable default, then expose audio as an optional consumer
# port for the example BD's final connectivity check.
set_property -dict [list CONFIG.DVI_ONLY {0} CONFIG.ENABLE_HDMI_AUDIO {1}] $cell
make_bd_intf_pins_external [get_bd_intf_pins $cell/s_axis_audio_pcm]
make_bd_pins_external [get_bd_pins $cell/audio_pcm_clk]
validate_bd_design

save_bd_design
set bd_file [get_files -quiet embedded_video_ip_catalog_validation.bd]
if {[llength $bd_file] != 1} { error "Catalog validation Block Design was not saved" }
if {[get_property VLNV $cell] ne "ArthurPanFPGA:video:embedded_video_ip:3.0"} {
  error "Composite IP VLNV does not match version 3.0"
}
set_property -dict [list CONFIG.DIRECTION 1 CONFIG.DVI_ONLY 0 CONFIG.ENABLE_HDMI_AUDIO 1] $cell
foreach name {m_axis_video m_axis_audio_pcm tmds_rx} {
  set intf [get_bd_intf_pins -quiet embedded_video_ip_0/$name]
  if {[llength $intf] != 1} {error "Missing RX interface $name"}
}
foreach name {rx_ref_clk rx_axis_clk rx_hpd rx_ddc_sda rx_ddc_scl rx_irq rx_audio_ref_valid rx_audio_ref_ce} {
  if {![llength [get_bd_pins -quiet embedded_video_ip_0/$name]]} {error "Missing RX pin $name"}
}
puts "EVIP_RX_CATALOG_PASS"
puts "EMBEDDED_VIDEO_IP_CATALOG_PASS: ArthurPanFPGA:video:embedded_video_ip:3.0 mode_masks=256 mode_dvi_audio_states=$primary_states"
close_project
