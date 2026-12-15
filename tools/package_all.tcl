if {$argc != 3} { error "用法：package_all.tcl 仓库根目录 IP仓库目录 Composite工程目录" }
set repo_root [file normalize [lindex $argv 0]]
set output_repo [file normalize [lindex $argv 1]]
set project_dir [file normalize [lindex $argv 2]]
set retired_core [file join $output_repo ArthurPanFPGA video_pipeline]
if {[file exists $retired_core]} { file delete -force $retired_core }
source [file join $repo_root tools package_composite_ip.tcl]
set metadata_python ""
if {[info exists ::env(FPGA_FLOW_PYTHON)] && [file executable $::env(FPGA_FLOW_PYTHON)]} {
  set metadata_python $::env(FPGA_FLOW_PYTHON)
}
if {$metadata_python eq ""} { set metadata_python [auto_execok python3.15] }
if {$metadata_python eq ""} { set metadata_python [auto_execok python3] }
if {$metadata_python eq ""} { set metadata_python [auto_execok python] }
if {$metadata_python eq ""} { error "Python is required to write package metadata." }
set had_pythonhome [info exists ::env(PYTHONHOME)]
set had_pythonpath [info exists ::env(PYTHONPATH)]
if {$had_pythonhome} { set saved_pythonhome $::env(PYTHONHOME) }
if {$had_pythonpath} { set saved_pythonpath $::env(PYTHONPATH) }
unset -nocomplain ::env(PYTHONHOME) ::env(PYTHONPATH)
set metadata_status [catch {exec $metadata_python [file join $repo_root tools generate_package_metadata.py] --root $repo_root --package [file join $output_repo ArthurPanFPGA embedded_video_ip] --vivado-version [version -short]} metadata_error]
if {$had_pythonhome} { set ::env(PYTHONHOME) $saved_pythonhome }
if {$had_pythonpath} { set ::env(PYTHONPATH) $saved_pythonpath }
if {$metadata_status} {
    error "Package metadata generation failed: $metadata_error"
}
puts "EMBEDDED_VIDEO_IP_PACKAGE_STAGE_PASS: $output_repo"
