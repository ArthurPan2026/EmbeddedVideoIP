set root [file normalize [file join [file dirname [info script]] ..]]
open_checkpoint [lindex $argv 0]
source $root/tools/evip_bufr_modes.tcl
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
