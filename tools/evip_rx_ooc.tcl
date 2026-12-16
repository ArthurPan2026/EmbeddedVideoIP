set root [file normalize [file join [file dirname [info script]] ..]]
set_part xc7z020clg400-1
set hdl $root/ip/video_pipeline_1_0/hdl
read_verilog -sv [glob $hdl/evip_rx*.sv]
read_verilog -sv $hdl/hdmi_bch_ecc.sv
read_verilog $hdl/embedded_video_ip_top.v
synth_design -mode out_of_context -top embedded_video_ip_top -generic DIRECTION=1 -generic ENABLE_HDMI_AUDIO=1 -part xc7z020clg400-1
report_utilization -file rx_ooc.rpt
if {[llength [get_cells -hier -filter {REF_NAME =~ OSERDES*}]]} {error "RX contains transmitter"}
if {[llength [get_cells -hier -filter {REF_NAME == ISERDESE2}]]!=6} {error "RX lane count"}
if {[llength [get_cells -hier -filter {REF_NAME == IOBUF}]] != 1} {error "DDC SDA pad missing"}
puts EVIP_RX_SYNTH_PASS
