# FPGAFlow invokes each physical hold pass in a fresh Vivado process. This
# dispatcher keeps the implementation inside the existing project input set.
if {$argc < 1} { error "Usage: route_composite.tcl <route|hold-pass|hold-verify|route-detour|signoff> ..." }
set action [lindex $argv 0]
source [file join [file normalize [lindex $argv 1]] tools profile_timing_scenarios.tcl]
source [file join [file normalize [lindex $argv 1]] tools hold_margin.tcl]

switch -- $action {
    route {
        if {$argc != 6} {
            error "Usage: route_composite.tcl route repo_root synthesis_dcp output_dir profile_manifest timing_policy"
        }
        set repo_root [file normalize [lindex $argv 1]]
        set synthesis_dcp [file normalize [lindex $argv 2]]
        set output_dir [file normalize [lindex $argv 3]]
        set manifest_path [file normalize [lindex $argv 4]]
        set timing_policy [file normalize [lindex $argv 5]]
        if {![file isfile $synthesis_dcp] || ![file isfile $manifest_path] || ![file isfile $timing_policy]} {
            error "Missing synthesis checkpoint, profile manifest or timing policy"
        }
        file mkdir $output_dir
        set profiles [evip_hold_read_profile_rows $manifest_path]
        set route_profile {}
        foreach row $profiles {
            if {[lindex $row 1] eq "1080p60"} { set route_profile $row }
        }
        if {$route_profile eq {}} { error "The 1080p60 route profile is missing" }

        open_checkpoint $synthesis_dcp
        set runtime_xdc [file join $output_dir runtime_multi_mode_constraints.xdc]
        write_xdc -force -file $runtime_xdc
        qor_apply_profile_dividers $route_profile
        set route_static_xdc [file join $output_dir route_1080p60_static.xdc]
        # opt_design may absorb the CLKINSEL inverter into the MMCM.
        foreach phase {initial opt_design place_design phys_opt_design route_design} {
            if {$phase ne "initial"} { $phase }
            qor_generate_static_profile_xdc $runtime_xdc $route_static_xdc [lindex $route_profile 5] [lindex $route_profile 1] [qor_clkinsel_inverted]
            reset_timing
            read_xdc -no_add $route_static_xdc
            update_timing
            qor_check_static_clocks $route_profile
            # Placement and routing pressure only. Reload the clean static XDC
            # after routing and at every signoff pass, with no extra uncertainty.
            if {$phase ne "route_design"} {
                set pix [get_clocks -of_objects [get_pins -hier -filter {NAME =~ *video_output/clocks/logic_pixel_buffer/O}]]
                if {[llength $pix] != 1} { error "Missing unique pixel clock" }
                set_clock_uncertainty -setup 0.750 $pix
                set_clock_uncertainty -setup 0.850 [get_clocks aclk]
            }
        }
        set routed_dcp [file join $output_dir routed_1080p60.dcp]
        report_utilization -file [file join $output_dir hold_util_before.rpt]
        write_checkpoint -force $routed_dcp
        close_design
        puts "EMBEDDED_VIDEO_IP_TIMING_BASELINE_ROUTE_PASS: profile=1080p60 part=xc7z020clg400-1"
    }
    hold-pass {
        if {$argc != 15} {
            error "Usage: route_composite.tcl hold-pass repo_root checkpoint output_dir runtime_xdc profile_manifest profile sweep sweep_dir candidate_limit target_whs guardband collection_limit directive max_refinement_passes"
        }
        set repo_root [file normalize [lindex $argv 1]]
        set policy [dict create \
            candidate_slack_limit_ns [lindex $argv 9] \
            target_whs_ns [lindex $argv 10] \
            target_guardband_ns [lindex $argv 11] \
            collection_limit [lindex $argv 12] \
            directive [lindex $argv 13] \
            max_refinement_passes [lindex $argv 14]]
        set manifest_path [file normalize [lindex $argv 5]]
        set profile_rows [evip_hold_read_profile_rows $manifest_path]
        set audit [evip_hold_profile_pass \
            [lindex $argv 2] [lindex $argv 3] [lindex $argv 4] $profile_rows \
            [lindex $argv 6] [lindex $argv 7] [lindex $argv 8] $policy]
        puts "EVIP_HOLD_PROFILE_PASS: profile=[lindex $argv 6] sweep=[lindex $argv 7] candidates=[dict get $audit candidate_path_count] targets=[dict get $audit unique_target_count] remaining=[dict get $audit remaining_target_violations] checkpoint_sha256=[dict get $audit routed_checkpoint_sha256]"
    }
    hold-verify {
        if {$argc != 13} {
            error "Usage: route_composite.tcl hold-verify repo_root checkpoint output_dir runtime_xdc profile_manifest route_static_xdc candidate_limit target_whs guardband collection_limit sweep_count route_detour_manifest"
        }
        set repo_root [file normalize [lindex $argv 1]]
        set sweep_count [lindex $argv 11]
        set policy [dict create \
            candidate_slack_limit_ns [lindex $argv 7] \
            target_whs_ns [lindex $argv 8] \
            target_guardband_ns [lindex $argv 9] \
            collection_limit [lindex $argv 10] \
            max_profile_sweeps $sweep_count]
        set profile_rows [evip_hold_read_profile_rows [file normalize [lindex $argv 5]]]
        evip_hold_verify_common_checkpoint \
            [lindex $argv 2] [lindex $argv 3] [lindex $argv 4] [lindex $argv 6] \
            $profile_rows "1080p60" $policy $sweep_count [file normalize [lindex $argv 12]]
    }
    route-detour {
        if {$argc != 7} {
            error "Usage: route_composite.tcl route-detour repo_root checkpoint output_dir route_static_xdc route_detour_manifest output_checkpoint"
        }
        set output_dir [file normalize [lindex $argv 3]]
        file mkdir $output_dir
        evip_hold_route_pin_detours \
            [lindex $argv 2] $output_dir [lindex $argv 4] [lindex $argv 5] [lindex $argv 6]
    }
    signoff {
        if {$argc != 8} {
            error "Usage: route_composite.tcl signoff repo_root checkpoint output_dir runtime_xdc profile_manifest timing_policy metric_path_limit"
        }
        set repo_root [file normalize [lindex $argv 1]]
        set checkpoint [file normalize [lindex $argv 2]]
        set output_dir [file normalize [lindex $argv 3]]
        set runtime_xdc [file normalize [lindex $argv 4]]
        set manifest_path [file normalize [lindex $argv 5]]
        set timing_policy [file normalize [lindex $argv 6]]
        set metric_path_limit [lindex $argv 7]
        set profiles [evip_hold_read_profile_rows $manifest_path]
        foreach row $profiles {
            set profile_name [lindex $row 1]
            set profile_dir [file join $output_dir profiles $profile_name]
            file mkdir $profile_dir
            open_checkpoint $checkpoint
            qor_write_profile_reports $row $profile_dir $runtime_xdc $timing_policy $metric_path_limit
        }
        open_checkpoint $checkpoint
        reset_timing
        read_xdc -no_add $runtime_xdc
        update_timing
        report_timing_summary -delay_type min_max -file [file join $output_dir combined_runtime_timing_summary.rpt]
        report_pulse_width -all_violators -limit $metric_path_limit -file [file join $output_dir pulse_width_combined.rpt]
        report_drc -file [file join $output_dir drc_combined.rpt]
        close_design
        puts "EMBEDDED_VIDEO_IP_TIMING_SIGNOFF_REPORTS_PASS: profiles=[llength $profiles]"
    }
    default { error "Unknown route_composite.tcl action: $action" }
}
