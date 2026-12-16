open_checkpoint loop.dcp
foreach {buf output div} {logic_pixel_buffer CLKOUT2 10 u_serdes_bufr CLKOUT1 10 u_tmds_bufio CLKOUT0 2} {
  set target [get_pins clocks/$buf/O]
  set parent [get_pins clocks/serializer_mmcm/CLKIN2]
  create_generated_clock -name loop_$buf -source $parent -multiply_by 54 -divide_by $div $target
}
report_clocks -file review_clocks.rpt
report_cdc -details -file review_cdc.rpt
report_timing_summary -file review_timing.rpt
