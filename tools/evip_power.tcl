foreach folder $argv {
  open_checkpoint [file join $folder loop.dcp]
  report_power -file [file join $folder power.rpt]
  report_utilization -hierarchical -file [file join $folder area.rpt]
  close_design
}
