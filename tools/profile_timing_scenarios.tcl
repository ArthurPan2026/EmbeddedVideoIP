# Per-mode static timing scenarios, adapted from the verified GBA 08 flow.

proc qor_generate_static_profile_xdc {snapshot output_xdc case_value} {
    set input [open $snapshot r]
    set output [open $output_xdc w]
    set skip_group 0
    set inserted_case 0
    set removed_profile_clock_definitions 0
    set removed_profile_clock_names [dict create]
    set expected_profile_clock_names {}
    foreach profile {480 720 1080p30 1080p60} {
        foreach suffix {serial serdes pixel monitor} {
            lappend expected_profile_clock_names "evip_${profile}_${suffix}"
        }
    }
    while {[gets $input line] >= 0} {
        if {$skip_group} {
            if {![string match "*\\" $line]} { set skip_group 0 }
            continue
        }
        if {[regexp {^[[:space:]]*set_clock_groups[[:space:]]+-name[[:space:]]+evip_runtime_modes([[:space:]]|$)} $line]} {
            if {[string match "*\\" $line]} { set skip_group 1 }
            continue
        }
        if {[regexp {^[[:space:]]*create_generated_clock[[:space:]]+-name[[:space:]]+(evip_[^[:space:]]+)} $line -> clock_name]} {
            if {!$inserted_case} {
                puts $output [format {set_case_analysis %s [get_pins -quiet -hier -filter {NAME =~ *video_output/clocks/serializer_mmcm/CLKINSEL}]} $case_value]
                set inserted_case 1
            }
            dict set removed_profile_clock_names $clock_name 1
            incr removed_profile_clock_definitions
            continue
        }
        puts $output $line
    }
    close $input
    close $output
    set removed_profile_clock_names [lsort [dict keys $removed_profile_clock_names]]
    set expected_profile_clock_names [lsort $expected_profile_clock_names]
    if {!$inserted_case || $removed_profile_clock_names ne $expected_profile_clock_names} {
        error "Expected all 16 unique runtime profile clocks; removed $removed_profile_clock_definitions definitions for {$removed_profile_clock_names}"
    }
    puts "EVIP_STATIC_PROFILE_CLOCKS_REMOVED: unique=[llength $removed_profile_clock_names] definitions=$removed_profile_clock_definitions"
}

proc qor_apply_profile_dividers {profile_row} {
    lassign $profile_row id profile_name clock_prefix ref_pin ref_clock case_value \
        divide0 divide1 divide2 divide3 ref_period serial_period serdes_period pixel_period monitor_period
    set mmcm_cells [get_cells -quiet -hier -filter {REF_NAME == MMCME2_ADV && NAME =~ *serializer_mmcm}]
    if {[llength $mmcm_cells] != 1} {
        error "$profile_name expected exactly one serializer_mmcm; found [llength $mmcm_cells]"
    }
    set mmcm [lindex $mmcm_cells 0]
    set_property CLKOUT0_DIVIDE_F [format %.1f $divide0] $mmcm
    set_property CLKOUT1_DIVIDE $divide1 $mmcm
    set_property CLKOUT2_DIVIDE $divide2 $mmcm
    set_property CLKOUT3_DIVIDE $divide3 $mmcm
}

proc qor_collect_profile_clocks {output_path} {
    set clocks {}
    set stream [open $output_path w]
    foreach {suffix pin_pattern} {
        serial *video_output/clocks/u_tmds_bufio/O
        serdes *video_output/clocks/u_serdes_bufr/O
        pixel *video_output/clocks/logic_pixel_buffer/O
        monitor *video_output/clocks/serial_monitor_buffer/O
    } {
        set pins [get_pins -quiet -hier -filter "NAME =~ $pin_pattern"]
        if {[llength $pins] != 1} {
            error "Expected exactly one $suffix output clock pin; found [llength $pins]"
        }
        set pin_clocks [get_clocks -quiet -of_objects $pins]
        if {[llength $pin_clocks] != 1} {
            error "Expected exactly one active $suffix clock; found [llength $pin_clocks]"
        }
        set clock [lindex $pin_clocks 0]
        set period [get_property PERIOD $clock]
        if {![string is double -strict $period]} {
            error "$suffix clock period is not numeric: $period"
        }
        puts $stream "${suffix}_clock_name=[get_property NAME $clock]"
        puts $stream "${suffix}_period_ns=[format %.6f $period]"
        lappend clocks $clock
    }
    close $stream
    return $clocks
}

proc qor_collect_path_metrics {paths label} {
    if {[llength $paths] == 0} { error "$label returned no fully constrained timing paths" }
    set wns 1.0e30
    set tns 0.0
    set failing 0
    foreach path $paths {
        set slack [get_property SLACK $path]
        if {![string is double -strict $slack]} { error "$label has nonnumeric slack" }
        if {$slack < $wns} { set wns $slack }
        if {$slack < 0.0} { set tns [expr {$tns + $slack}]; incr failing }
    }
    return [list $wns $tns $failing [llength $paths]]
}

proc qor_write_profile_metrics {profile_clocks output_path path_limit} {
    set all_setup [get_timing_paths -quiet -setup -no_report_unconstrained -max_paths $path_limit -nworst 1]
    set all_hold [get_timing_paths -quiet -hold -no_report_unconstrained -max_paths $path_limit -nworst 1]
    set video_setup [get_timing_paths -quiet -setup -no_report_unconstrained -from $profile_clocks -to $profile_clocks -max_paths $path_limit -nworst 1]
    set video_hold [get_timing_paths -quiet -hold -no_report_unconstrained -from $profile_clocks -to $profile_clocks -max_paths $path_limit -nworst 1]
    foreach {paths label} [list $all_setup all_setup $all_hold all_hold $video_setup video_setup $video_hold video_hold] {
        if {[llength $paths] >= $path_limit} { error "$label reached the $path_limit-path collection cap" }
    }
    set all_setup_metrics [qor_collect_path_metrics $all_setup all_setup]
    set all_hold_metrics [qor_collect_path_metrics $all_hold all_hold]
    set video_setup_metrics [qor_collect_path_metrics $video_setup video_setup]
    set video_hold_metrics [qor_collect_path_metrics $video_hold video_hold]
    set stream [open $output_path w]
    foreach {prefix metrics} [list all_setup $all_setup_metrics all_hold $all_hold_metrics video_setup $video_setup_metrics video_hold $video_hold_metrics] {
        lassign $metrics wns tns failing count
        if {[string match "*hold" $prefix]} {
            set slack_name whs
            set total_name ths
        } else {
            set slack_name wns
            set total_name tns
        }
        puts $stream "${prefix}_${slack_name}_ns=[format %.6f $wns]"
        puts $stream "${prefix}_${total_name}_ns=[format %.6f $tns]"
        puts $stream "${prefix}_failing_paths=$failing"
        puts $stream "${prefix}_path_count=$count"
    }
    close $stream
}

proc qor_write_profile_reports {profile_row report_root runtime_xdc policy_path path_limit} {
    lassign $profile_row id profile_name clock_prefix ref_pin ref_clock case_value \
        divide0 divide1 divide2 divide3 ref_period serial_period serdes_period pixel_period monitor_period
    set report_root [file normalize $report_root]
    file mkdir $report_root
    set xdc_snapshot [file join $report_root static_profile.xdc]
    qor_generate_static_profile_xdc $runtime_xdc $xdc_snapshot $case_value
    qor_apply_profile_dividers $profile_row
    reset_timing
    read_xdc -no_add $xdc_snapshot
    update_timing

    set clock_map [file join $report_root profile_clock_map.tsv]
    set profile_clocks [qor_collect_profile_clocks $clock_map]
    qor_write_profile_metrics $profile_clocks [file join $report_root profile_timing_metrics.tsv] $path_limit
    report_timing_summary -delay_type min_max -file [file join $report_root timing_summary.rpt]
    report_timing -quiet -setup -max_paths 50 -input_pins -file [file join $report_root worst_setup.rpt]
    report_timing -quiet -hold -max_paths 50 -input_pins -file [file join $report_root worst_hold.rpt]
    report_methodology -file [file join $report_root methodology.rpt]
    report_cdc -details -file [file join $report_root cdc.rpt]
    report_bus_skew -warn_on_violation -file [file join $report_root bus_skew.rpt]
    report_clocks -file [file join $report_root clocks.rpt]
    report_clock_interaction -file [file join $report_root clock_interaction.rpt]
    report_drc -file [file join $report_root drc.rpt]
    report_pulse_width -all_violators -limit 100000 -file [file join $report_root pulse_width.rpt]
    close_design
}
