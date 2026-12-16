# BUFR also creates a divide-by-one clock per MMCM reference.
# Keep each copy with its parent. These clocks cannot run concurrently.
set bufr_outputs [get_clocks -of_objects [get_pins main_source.clocks/u_serdes_bufr/O] -filter {NAME !~ loop_*}]
set mux_groups [list -group [get_clocks loop_*]]
foreach clk $bufr_outputs {
  set parent [get_property MASTER_CLOCK $clk]
  set input_name [get_property MASTER_CLOCK [get_clocks $parent]]
  set siblings [get_clocks -of_objects [get_pins main_source.clocks/serializer_mmcm/CLKOUT*] -filter "MASTER_CLOCK == $input_name"]
  if {![llength $siblings]} {error "Missing sibling clocks for $clk"}
  lappend mux_groups -group [concat $siblings $clk]
}
if {[llength $bufr_outputs]} {set_clock_groups -name loop_bufr_modes -physically_exclusive {*}$mux_groups}
