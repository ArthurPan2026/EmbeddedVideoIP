if {$argc < 1 || $argc > 2} {
  error "Usage: vivado -mode gui -source create_gui_project.tcl -tclargs IP_REPO_DIR ?PROJECT_DIR?"
}

set input_ip_repo [file normalize [lindex $argv 0]]
set component_file [file join $input_ip_repo ArthurPanFPGA embedded_video_ip component.xml]
if {![file isfile $component_file]} {
  error "IP repository does not contain ArthurPanFPGA/embedded_video_ip/component.xml: $input_ip_repo"
}

set script_dir [file dirname [file normalize [info script]]]
set repo_root [file normalize [file join $script_dir .. .. ..]]
set version_file [file join $repo_root VERSION]
if {![file isfile $version_file]} {
  error "Cannot determine the expected EmbeddedVideoIP package version: $version_file"
}
set version_fd [open $version_file r]
set expected_version [string trim [read $version_fd]]
close $version_fd
set component_fd [open $component_file r]
set component_text [read $component_fd]
close $component_fd
if {![regexp {<xilinx:displayName>EmbeddedVideoIP ([^<]+)</xilinx:displayName>} $component_text match package_version]} {
  error "The IP repository does not declare an EmbeddedVideoIP product version"
}
if {$package_version ne $expected_version} {
  error "IP repository version $package_version does not match this checkout version $expected_version; use the matching release package"
}
set version_token [string map {. _} $expected_version]
set project_name "EmbeddedVideoIP_Zybo_Z7_20_GUI_$version_token"
if {$argc == 2} {
  set project_dir [file normalize [lindex $argv 1]]
} else {
  set project_dir [file join $repo_root build fpga-flow gui-examples zybo_z7_20_v$expected_version]
}

if {[file exists $project_dir]} {
  error "Project output already exists; choose a new directory to avoid overwriting it: $project_dir"
}
file mkdir [file dirname $project_dir]

create_project $project_name $project_dir -part xc7z020clg400-1
set_property target_language Verilog [current_project]
set_property simulator_language Mixed [current_project]
set_property XPM_LIBRARIES {XPM_CDC XPM_FIFO} [current_project]

set project_ip_repo [file join $project_dir ip_repo]
file mkdir $project_ip_repo
foreach source_entry [glob -nocomplain -directory $input_ip_repo *] {
  file copy $source_entry $project_ip_repo
}
set_property ip_repo_paths [list $project_ip_repo] [current_project]
update_ip_catalog
set_msg_config -id {BD 41-1356} -new_severity INFO

set definitions [get_ipdefs -all ArthurPanFPGA:video:embedded_video_ip:2.0]
if {[llength $definitions] != 1} {
  error "Expected exactly one EmbeddedVideoIP 2.0 definition in the IP catalog"
}

set design_name embedded_video_ip_gui_example
create_bd_design $design_name
create_bd_cell -type ip -vlnv ArthurPanFPGA:video:embedded_video_ip:2.0 embedded_video_ip_0
set cell [get_bd_cells embedded_video_ip_0]
set_property -dict [list \
  CONFIG.ENABLE_720P60 {1} \
  CONFIG.ENABLE_1080P30 {1} \
  CONFIG.ENABLE_1080P60 {1} \
  CONFIG.DVI_ONLY {0} \
  CONFIG.ENABLE_HDMI_AUDIO {1} \
  CONFIG.AUDIO_SAMPLE_RATE_HZ {48000}] $cell

foreach name {s_axi s_axis_video s_axis_audio_pcm tmds_tx} {
  set intf [get_bd_intf_pins -quiet $cell/$name]
  if {[llength $intf] != 1} {
    error "Missing required EmbeddedVideoIP interface: $name"
  }
  make_bd_intf_pins_external -name $name $intf
}

foreach name {aclk aresetn hdmi_ref_clk audio_pcm_clk} {
  set pin [get_bd_pins -quiet $cell/$name]
  if {[llength $pin] != 1} {
    error "Missing required EmbeddedVideoIP port: $name"
  }
  make_bd_pins_external -name $name $pin
}

validate_bd_design
save_bd_design
set bd_file [get_files -quiet $design_name.bd]
if {[llength $bd_file] != 1} {
  error "Vivado did not save the example Block Design"
}

generate_target all $bd_file
set evip_instance [get_ips -quiet *embedded_video_ip_gui_example_embedded_video_ip_0_0]
if {[llength $evip_instance] != 1} {
  error "Vivado did not create exactly one EmbeddedVideoIP XCI instance"
}
if {[get_property IS_LOCKED $evip_instance]} {
  error "EmbeddedVideoIP example instance is locked; check its IP revision against the packaged coreRevision"
}

set wrapper_file [make_wrapper -files $bd_file -top]
if {![file isfile $wrapper_file]} {
  error "Vivado did not generate the Block Design wrapper"
}
add_files -norecurse $wrapper_file
set wrapper_module [format "%s_wrapper" $design_name]
set_property top $wrapper_module [current_fileset]
update_compile_order -fileset sources_1

set xpr_file [file join $project_dir [format "%s.xpr" $project_name]]
if {![file isfile $xpr_file]} {
  error "Vivado project file was not created: $xpr_file"
}
puts "EMBEDDED_VIDEO_IP_GUI_PROJECT_READY: $xpr_file"
