# Targeted post-route hold-margin repair for EmbeddedVideoIP.
# Temporary min-delay constraints guide physical optimization and are removed
# before any timing-signoff reports are produced.

proc evip_hold_file_sha256 {path} {
    if {![file isfile $path]} { error "Missing hold-audit input: $path" }
    return [lindex [exec sha256sum -- $path] 0]
}

proc evip_hold_launch_clock_pin {path} {
    set data_start_name [get_property STARTPOINT_PIN $path]
    set data_start [get_pins -quiet $data_start_name]
    if {[llength $data_start] != 1} {
        error "Hold candidate has no unique data startpoint pin: $data_start_name"
    }
    set source_cell [get_cells -quiet -of_objects $data_start]
    if {[llength $source_cell] != 1} {
        error "Hold candidate does not launch from one sequential cell: $data_start_name"
    }
    set launch_clock [get_property STARTPOINT_CLOCK $path]
    if {$launch_clock eq {}} { error "Hold candidate has no launch clock: $data_start_name" }
    set matches {}
    foreach clock_pin [get_pins -quiet -of_objects $source_cell -filter {IS_CLOCK}] {
        foreach clock [get_clocks -quiet -of_objects $clock_pin] {
            if {[get_property NAME $clock] eq $launch_clock} {
                lappend matches $clock_pin
                break
            }
        }
    }
    if {[llength $matches] != 1} {
        error "Expected one launch clock pin for $data_start_name/$launch_clock; found [llength $matches]"
    }
    return [lindex $matches 0]
}

proc evip_hold_validate_anchors {from_pin to_pin} {
    set from_objects [get_pins -quiet $from_pin]
    set to_objects [get_pins -quiet $to_pin]
    if {[llength $from_objects] != 1 ||
        [get_property DIRECTION $from_objects] ne "IN" ||
        [get_property IS_CLOCK $from_objects] ne "1"} {
        error "Temporary hold target source is not a unique sequential clock pin: $from_pin"
    }
    if {[llength $to_objects] != 1 ||
        [get_property DIRECTION $to_objects] ne "IN" ||
        [get_property IS_CLOCK $to_objects] eq "1"} {
        error "Temporary hold target endpoint is not a unique data input pin: $to_pin"
    }
}

proc evip_hold_min_delay_target {data_delay slack target_whs guardband} {
    foreach value [list $data_delay $slack $target_whs $guardband] {
        if {![string is double -strict $value]} {
            error "Hold target calculation requires numeric timing values"
        }
    }
    # In Vivado, the measured constrained hold slack is the default slack minus
    # set_min_delay. Use the requested WHS plus guardband directly. Adding
    # DATAPATH_DELAY - SLACK here double-counts the default hold requirement.
    set target [expr {double($target_whs) + double($guardband)}]
    if {$target <= 0.0} { error "Derived hold min-delay target is not positive" }
    return [format %.6f $target]
}

proc evip_hold_target_violation_summary {targets} {
    set violating_targets 0
    set measured_paths 0
    set minimum_slack 1.0e30
    dict for {key record} $targets {
        set from_pin [get_pins -quiet [dict get $record from]]
        set to_pin [get_pins -quiet [dict get $record to]]
        set paths [get_timing_paths -quiet -hold -no_report_unconstrained \
            -from $from_pin -to $to_pin -max_paths 1000 -nworst 1000]
        if {[llength $paths] == 0} {
            error "Hold target has no measurable path while min-delay constraints are active: $key"
        }
        set target_violated 0
        foreach path $paths {
            set slack [get_property SLACK $path]
            if {$slack eq {} || ![string is double -strict $slack]} {
                error "Hold target path has no numeric slack: $key"
            }
            if {$slack < $minimum_slack} { set minimum_slack $slack }
            if {$slack < 0.0} { set target_violated 1 }
            incr measured_paths
        }
        if {$target_violated} { incr violating_targets }
    }
    if {$minimum_slack == 1.0e30} { set minimum_slack 0.0 }
    return [dict create violating_target_count $violating_targets \
        measured_path_count $measured_paths minimum_constraint_slack_ns $minimum_slack]
}

proc evip_hold_write_key_values {path values} {
    set stream [open $path w]
    foreach key [lsort [dict keys $values]] {
        puts $stream "$key=[dict get $values $key]"
    }
    close $stream
}

proc evip_hold_read_route_detours {manifest_path} {
    set stream [open $manifest_path r]
    set header [gets $stream]
    set expected_header "name\tfrom_pin\troute_pin\tto_pin\tmin_delay_ps\tmax_delay_ps\ttarget_whs_ns\tfallback_method\tfallback_min_delay_ns"
    if {$header ne $expected_header} {
        close $stream
        error "Unexpected route-detour manifest header: $manifest_path"
    }
    set rows {}
    set names [dict create]
    set targets [dict create]
    while {[gets $stream line] >= 0} {
        if {[string trim $line] eq {}} { continue }
        set fields [split $line "\t"]
        if {[llength $fields] != 9} {
            close $stream
            error "Malformed route-detour manifest row: $line"
        }
        lassign $fields name from_pin route_pin to_pin min_delay_ps max_delay_ps target_whs_ns fallback_method fallback_min_delay_ns
        if {$name eq {} || [dict exists $names $name] ||
            ![string is integer -strict $min_delay_ps] ||
            ![string is integer -strict $max_delay_ps] ||
            ![string is double -strict $target_whs_ns] ||
            ![string is double -strict $fallback_min_delay_ns] ||
            $min_delay_ps <= 0 || $max_delay_ps <= $min_delay_ps ||
            $target_whs_ns <= 0.0 ||
            ![string match {none} $fallback_method] && ![string match {standard_hold_fix} $fallback_method] ||
            $fallback_method eq "standard_hold_fix" && $fallback_min_delay_ns <= $target_whs_ns} {
            close $stream
            error "Invalid or duplicate route-detour row: $line"
        }
        set pair "$from_pin|$to_pin"
        if {[dict exists $targets $pair]} {
            close $stream
            error "Duplicate route-detour timing endpoint pair: $pair"
        }
        dict set names $name 1
        dict set targets $pair 1
        lappend rows $fields
    }
    close $stream
    if {[llength $rows] == 0} { error "Route-detour manifest contains no endpoints" }
    return $rows
}

proc evip_hold_route_path_summary {from_pin to_pin path_limit} {
    set paths [get_timing_paths -quiet -hold -no_report_unconstrained \
        -from $from_pin -to $to_pin -max_paths $path_limit -nworst $path_limit]
    if {[llength $paths] == 0 || [llength $paths] >= $path_limit} {
        error "Route-detour endpoint pair is untimed or exceeded the path cap: $from_pin -> $to_pin"
    }
    set worst_slack 1.0e30
    set launches [dict create]
    set captures [dict create]
    foreach path $paths {
        set slack [get_property SLACK $path]
        if {$slack eq {} || ![string is double -strict $slack]} {
            error "Route-detour path has no numeric hold slack: $from_pin -> $to_pin"
        }
        if {$slack < $worst_slack} { set worst_slack $slack }
        set launch_clock [get_property STARTPOINT_CLOCK $path]
        set capture_clock [get_property ENDPOINT_CLOCK $path]
        if {$launch_clock ne {}} { dict set launches $launch_clock 1 }
        if {$capture_clock ne {}} { dict set captures $capture_clock 1 }
    }
    return [dict create path_count [llength $paths] worst_slack_ns $worst_slack \
        launch_clocks [lsort [dict keys $launches]] capture_clocks [lsort [dict keys $captures]]]
}

proc evip_hold_route_pin_detours {checkpoint output_dir profile_xdc manifest_path output_checkpoint} {
    set checkpoint [file normalize $checkpoint]
    set output_dir [file normalize $output_dir]
    set profile_xdc [file normalize $profile_xdc]
    set manifest_path [file normalize $manifest_path]
    set output_checkpoint [file normalize $output_checkpoint]
    file mkdir $output_dir
    set rows [evip_hold_read_route_detours $manifest_path]
    set audit_path [file join $output_dir route_detour_apply.tsv]
    set opened 0
    set failure [catch {
        if {![file isfile $checkpoint] || ![file isfile $profile_xdc]} {
            error "Missing routed checkpoint or route-profile XDC for pin detours"
        }
        open_checkpoint $checkpoint
        set opened 1
        reset_timing
        read_xdc -no_add $profile_xdc
        update_timing
        report_utilization -file [file join $output_dir utilization_before.rpt]
        set audit [open $audit_path w]
        puts $audit "name\tfrom_pin\troute_pin\tto_pin\ttarget_whs_ns\tmin_delay_ps\tmax_delay_ps\tfallback_method\tfallback_min_delay_ns\tfallback_constraint_before_ns\tfallback_constraint_after_ns\tbefore_slack_ns\tafter_slack_ns\tpath_count\tstatus"
        foreach row $rows {
            lassign $row name from_name route_name to_name min_delay_ps max_delay_ps target_whs_ns fallback_method fallback_min_delay_ns
            set from_pin [get_pins -quiet $from_name]
            set route_pin [get_pins -quiet $route_name]
            set to_pin [get_pins -quiet $to_name]
            if {[llength $from_pin] != 1 || [get_property DIRECTION $from_pin] ne "IN" ||
                [get_property IS_CLOCK $from_pin] ne "1"} {
                error "Route-detour source is not one sequential clock pin: $from_name"
            }
            foreach {label pin} [list route $route_pin endpoint $to_pin] {
                if {[llength $pin] != 1 || [get_property DIRECTION $pin] ne "IN" ||
                    [get_property IS_CLOCK $pin] eq "1"} {
                    error "Route-detour $label is not one data-input pin: $name"
                }
            }
            set before [evip_hold_route_path_summary $from_pin $to_pin 10000]
            set report_stub [file join $output_dir $name]
            report_timing -quiet -hold -max_paths 10 -from $from_pin -to $to_pin \
                -input_pins -path_type full_clock_expanded -file "${report_stub}_before.rpt"
            route_design -unroute -pins $route_pin
            route_design -pins $route_pin -min_delay $min_delay_ps -max_delay $max_delay_ps
            update_timing
            set after [evip_hold_route_path_summary $from_pin $to_pin 10000]
            set fallback_constraint_before "none"
            set fallback_constraint_after "none"
            set status "route_detour"
            if {[dict get $after worst_slack_ns] < double($target_whs_ns) &&
                $fallback_method eq "standard_hold_fix"} {
                set_min_delay $fallback_min_delay_ns -from $from_pin -to $to_pin
                update_timing
                set constrained_before [evip_hold_route_path_summary $from_pin $to_pin 10000]
                set fallback_constraint_before [format %.6f [dict get $constrained_before worst_slack_ns]]
                phys_opt_design -hold_fix
                update_timing
                set constrained_after [evip_hold_route_path_summary $from_pin $to_pin 10000]
                set fallback_constraint_after [format %.6f [dict get $constrained_after worst_slack_ns]]
                report_exceptions -write_valid_exceptions -file [file join $output_dir "${name}_fallback_exceptions.rpt"]
                reset_timing
                read_xdc -no_add $profile_xdc
                update_timing
                set after [evip_hold_route_path_summary $from_pin $to_pin 10000]
                set status "standard_hold_fix"
            }
            if {[dict get $after worst_slack_ns] < double($target_whs_ns)} {
                set status "unresolved"
            }
            report_timing -quiet -hold -max_paths 10 -from $from_pin -to $to_pin \
                -input_pins -path_type full_clock_expanded -file "${report_stub}_after.rpt"
            puts $audit "$name\t$from_name\t$route_name\t$to_name\t$target_whs_ns\t$min_delay_ps\t$max_delay_ps\t$fallback_method\t$fallback_min_delay_ns\t$fallback_constraint_before\t$fallback_constraint_after\t[format %.6f [dict get $before worst_slack_ns]]\t[format %.6f [dict get $after worst_slack_ns]]\t[dict get $after path_count]\t$status"
        }
        close $audit
        update_timing
        report_utilization -file [file join $output_dir utilization_after.rpt]
        write_checkpoint -force $output_checkpoint
        set output_sha256 [evip_hold_file_sha256 $output_checkpoint]
        evip_hold_write_key_values [file join $output_dir route_detour_checkpoint.tsv] [dict create \
            source_checkpoint_sha256 [evip_hold_file_sha256 $checkpoint] \
            detoured_checkpoint_sha256 $output_sha256 \
            route_detour_manifest_sha256 [evip_hold_file_sha256 $manifest_path] \
            route_profile_xdc_sha256 [evip_hold_file_sha256 $profile_xdc] \
            route_detour_count [llength $rows]]
    } result options]
    if {$opened} { catch {close_design} }
    if {$failure} {
        if {[info exists audit]} { catch {close $audit} }
        return -options $options $result
    }
    puts "EVIP_HOLD_ROUTE_DETOUR_PASS: endpoints=[llength $rows] dcp=$output_checkpoint"
    return [dict create route_detour_count [llength $rows] output_checkpoint $output_checkpoint]
}

proc evip_hold_optimize_routed_checkpoint {checkpoint report_dir policy} {
    set checkpoint [file normalize $checkpoint]
    set report_dir [file normalize $report_dir]
    set original_xdc [file join $report_dir original_timing_constraints.xdc]
    set temporary_exceptions [file join $report_dir temporary_hold_exceptions.rpt]
    set valid_exceptions [file join $report_dir valid_exceptions_after_cleanup.xdc]
    set exceptions_report [file join $report_dir exceptions_after_cleanup.rpt]
    set before_util [file join $report_dir hold_util_before.rpt]
    set after_util [file join $report_dir hold_util_after.rpt]
    set candidates_file [file join $report_dir hold_candidates.tsv]
    set targets_file [file join $report_dir hold_targets.tsv]
    set audit_file [file join $report_dir hold_audit.tsv]
    set optimized_checkpoint "$checkpoint.holdopt.tmp.dcp"
    file mkdir $report_dir

    set opened 0
    set failure [catch {
        if {![file isfile $checkpoint]} { error "Missing routed checkpoint: $checkpoint" }
        open_checkpoint $checkpoint
        set opened 1
        report_utilization -file $before_util
        write_xdc -force -file $original_xdc
        if {![file isfile $original_xdc] || [file size $original_xdc] == 0} {
            error "Routed checkpoint did not export its original constraints"
        }
        set original_constraints_sha256 [evip_hold_file_sha256 $original_xdc]
        set original_stream [open $original_xdc r]
        set original_text [read $original_stream]
        close $original_stream
        if {[regexp -nocase {(^|\n)[ \t]*set_min_delay([ \t]|$)} $original_text]} {
            error "Original timing constraints already contain temporary set_min_delay commands"
        }

        set slack_limit [dict get $policy candidate_slack_limit_ns]
        set path_limit [dict get $policy collection_limit]
        set queried_paths [get_timing_paths -quiet -hold -no_report_unconstrained \
            -slack_lesser_than $slack_limit -max_paths $path_limit -nworst $path_limit]
        if {[llength $queried_paths] >= $path_limit} {
            error "Hold candidate collection reached its cap ($path_limit); refusing a partial repair set"
        }
        # Some Vivado builds return equality at -slack_lesser_than. Enforce
        # the mathematical strict boundary using the reported full-precision
        # SLACK value so a path exactly at the signed floor is not a candidate.
        set paths {}
        foreach path $queried_paths {
            if {[get_property SLACK $path] < $slack_limit} { lappend paths $path }
        }
        set candidate_count [llength $paths]

        set targets [dict create]
        set minimum_slack 1.0e30
        set candidate_stream [open $candidates_file w]
        puts $candidate_stream "from_pin\tto_pin\tdata_startpoint_pin\tdata_delay_ns\tslack_ns\tdefault_hold_requirement_ns\ttarget_min_delay_ns\tlaunch_clock\tcapture_clock"
        foreach path $paths {
            set slack [get_property SLACK $path]
            set data_delay [get_property DATAPATH_DELAY $path]
            if {$slack eq {} || $data_delay eq {} ||
                ![string is double -strict $slack] ||
                ![string is double -strict $data_delay]} {
                error "Hold candidate is missing numeric slack/datapath delay"
            }
            if {$slack < $minimum_slack} { set minimum_slack $slack }
            set data_start [get_property STARTPOINT_PIN $path]
            set end_pin [get_property ENDPOINT_PIN $path]
            set start_clock [get_property STARTPOINT_CLOCK $path]
            set end_clock [get_property ENDPOINT_CLOCK $path]
            if {$start_clock eq {} || $end_clock eq {}} {
                error "Hold candidate lacks launch/capture clocks: $data_start -> $end_pin"
            }
            set from_pin [evip_hold_launch_clock_pin $path]
            set to_objects [get_pins -quiet $end_pin]
            if {[llength $to_objects] != 1} {
                error "Hold candidate has no unique endpoint pin: $end_pin"
            }
            evip_hold_validate_anchors $from_pin $to_objects
            set from_name [get_property NAME [get_pins -quiet $from_pin]]
            set to_name [get_property NAME $to_objects]
            set target [evip_hold_min_delay_target $data_delay $slack \
                [dict get $policy target_whs_ns] [dict get $policy target_guardband_ns]]
            set default_hold_requirement [expr {double($data_delay) - double($slack)}]
            puts $candidate_stream "$from_name\t$to_name\t$data_start\t[format %.6f $data_delay]\t[format %.6f $slack]\t[format %.6f $default_hold_requirement]\t$target\t$start_clock\t$end_clock"
            set key "$from_name|$to_name"
            if {[dict exists $targets $key]} {
                set record [dict get $targets $key]
                if {$target > [dict get $record target_ns]} { dict set record target_ns $target }
                dict incr record path_count
                foreach {list_name item} [list startpoints $data_start launch_clocks $start_clock capture_clocks $end_clock] {
                    set current [dict get $record $list_name]
                    if {[lsearch -exact $current $item] < 0} { dict lappend record $list_name $item }
                }
                dict set targets $key $record
            } else {
                dict set targets $key [dict create from $from_name to $to_name \
                    target_ns $target path_count 1 startpoints [list $data_start] \
                    launch_clocks [list $start_clock] capture_clocks [list $end_clock]]
            }
        }
        close $candidate_stream

        set target_stream [open $targets_file w]
        puts $target_stream "from_pin\tto_pin\ttarget_ns\tpath_count\tlaunch_clocks\tcapture_clocks"
        set applied 0
        dict for {key record} $targets {
            set from_pin [get_pins -quiet [dict get $record from]]
            set to_pin [get_pins -quiet [dict get $record to]]
            evip_hold_validate_anchors $from_pin $to_pin
            set target [format %.6f [dict get $record target_ns]]
            set_min_delay $target -from $from_pin -to $to_pin
            puts $target_stream "[dict get $record from]\t[dict get $record to]\t$target\t[dict get $record path_count]\t[join [dict get $record launch_clocks] ,]\t[join [dict get $record capture_clocks] ,]"
            incr applied
        }
        close $target_stream

        report_exceptions -write_valid_exceptions -file $temporary_exceptions
        set temp_stream [open $temporary_exceptions r]
        set temp_text [read $temp_stream]
        close $temp_stream
        set reported [regexp -all -nocase {(^|\n)[ \t]*set_min_delay([ \t]|$)} $temp_text]
        if {$reported != $applied} {
            error "Temporary min-delay constraint count mismatch: applied=$applied reported=$reported"
        }

        if {$applied > 0} {
            puts "EVIP_HOLD_REPAIR_START: candidates=$candidate_count targets=$applied min_slack_ns=$minimum_slack"
            set hold_fix_strategy [dict get $policy directive]
            if {$hold_fix_strategy eq "standard_hold_fix"} {
                # Vivado 2025.2.1 ExploreWithHoldFix and standard hold-fix both crash in HAPSHoldFix for this YCbCr profile; serialize this isolated standard-hold attempt.
                set_param general.maxThreads 1
                puts "EVIP_HOLD_FIX_MODE: standard -hold_fix maxThreads=1"
                phys_opt_design -hold_fix
            } elseif {$hold_fix_strategy eq "timing_driven_route"} {
                puts "EVIP_HOLD_FIX_MODE: timing-driven route under per-target set_min_delay"
                route_design -directive Explore
            } else {
                puts "EVIP_HOLD_FIX_MODE: directive=$hold_fix_strategy"
                phys_opt_design -directive $hold_fix_strategy
            }
            update_timing
            set target_summary [evip_hold_target_violation_summary $targets]
            set remaining_target_count [dict get $target_summary violating_target_count]
            set refinement_passes 0
            set refinement_limit [dict get $policy max_refinement_passes]
            while {$remaining_target_count > 0 && $refinement_passes < $refinement_limit} {
                set previous_target_count $remaining_target_count
                incr refinement_passes
                puts "EVIP_HOLD_REPAIR_REFINEMENT_START: pass=$refinement_passes remaining_targets=$previous_target_count"
                phys_opt_design -aggressive_hold_fix
                update_timing
                set target_summary [evip_hold_target_violation_summary $targets]
                set remaining_target_count [dict get $target_summary violating_target_count]
                puts "EVIP_HOLD_REPAIR_REFINEMENT_RESULT: pass=$refinement_passes remaining_targets=$remaining_target_count minimum_slack_ns=[dict get $target_summary minimum_constraint_slack_ns]"
                if {$remaining_target_count >= $previous_target_count} {
                    puts "EVIP_HOLD_REPAIR_REFINEMENT_STALLED: no target-count reduction"
                    break
                }
            }
            puts "EVIP_HOLD_REPAIR_REFINEMENT_SUMMARY: passes=$refinement_passes remaining_targets=$remaining_target_count minimum_slack_ns=[dict get $target_summary minimum_constraint_slack_ns]"
        } else {
            puts "EVIP_HOLD_REPAIR_START: no hold paths below $slack_limit ns"
            set refinement_passes 0
            set remaining_target_count 0
            set target_summary [dict create measured_path_count 0 minimum_constraint_slack_ns 0.0]
        }
        report_utilization -file $after_util

        reset_timing
        read_xdc -no_add $original_xdc
        update_timing
        report_exceptions -file $exceptions_report
        report_exceptions -write_valid_exceptions -file $valid_exceptions
        set valid_stream [open $valid_exceptions r]
        set valid_text [read $valid_stream]
        close $valid_stream
        set remaining [regexp -all -nocase {(^|\n)[ \t]*set_min_delay([ \t]|$)} $valid_text]
        if {$remaining != 0} {
            error "Temporary set_min_delay commands remain after restoring original constraints"
        }

        set cleanup_timed 0
        set segmented 0
        dict for {key record} $targets {
            set from_pin [get_pins -quiet [dict get $record from]]
            set to_pin [get_pins -quiet [dict get $record to]]
            set restored_paths [get_timing_paths -quiet -hold -no_report_unconstrained \
                -from $from_pin -to $to_pin -max_paths 100 -nworst 100]
            if {[llength $restored_paths] == 0} { error "Hold target is untimed after restoring constraints: $key" }
            foreach restored $restored_paths {
                if {[get_property STARTPOINT_CLOCK $restored] eq {} ||
                    [get_property ENDPOINT_CLOCK $restored] eq {} ||
                    [get_property STARTPOINT_PIN $restored] eq {} ||
                    [get_property ENDPOINT_PIN $restored] eq {}} {
                    incr segmented
                }
            }
            incr cleanup_timed
        }
        if {$segmented != 0} { error "Hold repair segmented $segmented paths after constraint restoration" }
        write_checkpoint -force $optimized_checkpoint
    } result options]
    if {$opened} { catch {close_design} }
    if {$failure} {
        catch {file delete -force $optimized_checkpoint}
        return -options $options $result
    }
    file rename -force $optimized_checkpoint $checkpoint
    set audit [dict create \
        candidate_slack_limit_ns [dict get $policy candidate_slack_limit_ns] \
        target_whs_ns [dict get $policy target_whs_ns] \
        target_guardband_ns [dict get $policy target_guardband_ns] \
        candidate_path_count $candidate_count \
        candidate_detail_rows $candidate_count \
        aggressive_hold_refinement_passes $refinement_passes \
        remaining_target_violations $remaining_target_count \
        minimum_target_constraint_slack_ns [dict get $target_summary minimum_constraint_slack_ns] \
        minimum_candidate_slack_ns $minimum_slack \
        unique_target_count [dict size $targets] \
        applied_constraint_count $applied \
        temporary_constraints_reported $reported \
        temporary_constraints_remaining $remaining \
        original_constraints_restored 1 \
        original_constraints_sha256 $original_constraints_sha256 \
        path_segmentation_count $segmented \
        cleanup_timed_path_count $cleanup_timed \
        routed_checkpoint_sha256 [evip_hold_file_sha256 $checkpoint]]
    evip_hold_write_key_values $audit_file $audit
    puts "EVIP_HOLD_REPAIR_PASS: candidates=$candidate_count targets=$applied checkpoint_sha256=[dict get $audit routed_checkpoint_sha256]"
    return $audit
}

proc evip_hold_measure_route_detours {manifest_path output_path path_limit} {
    set rows [evip_hold_read_route_detours $manifest_path]
    set stream [open $output_path w]
    puts $stream "name\tfrom_pin\troute_pin\tto_pin\ttarget_whs_ns\tmin_delay_ps\tmax_delay_ps\tfallback_method\tfallback_min_delay_ns\tworst_slack_ns\tpath_count\tlaunch_clocks\tcapture_clocks"
    foreach row $rows {
        lassign $row name from_name route_name to_name min_delay_ps max_delay_ps target_whs_ns fallback_method fallback_min_delay_ns
        set from_pin [get_pins -quiet $from_name]
        set to_pin [get_pins -quiet $to_name]
        if {[llength $from_pin] != 1 || [llength $to_pin] != 1} {
            close $stream
            error "Route-detour path endpoint is missing from final profile: $name"
        }
        set measured [evip_hold_route_path_summary $from_pin $to_pin $path_limit]
        puts $stream "$name\t$from_name\t$route_name\t$to_name\t$target_whs_ns\t$min_delay_ps\t$max_delay_ps\t$fallback_method\t$fallback_min_delay_ns\t[format %.6f [dict get $measured worst_slack_ns]]\t[dict get $measured path_count]\t[join [dict get $measured launch_clocks] ,]\t[join [dict get $measured capture_clocks] ,]"
    }
    close $stream
    return [llength $rows]
}

proc evip_hold_verify_static_profile {checkpoint report_dir profile_row profile_xdc policy canonical_checkpoint_sha256 history_sweep_count route_detour_manifest} {
    set checkpoint [file normalize $checkpoint]
    set report_dir [file normalize $report_dir]
    set profile_name [lindex $profile_row 1]
    set check_file [file join $report_dir final_hold_check.tsv]
    set paths_file [file join $report_dir final_hold_candidates.tsv]
    set profile_xdc [file normalize $profile_xdc]
    set opened 0
    set failure [catch {
        open_checkpoint $checkpoint
        set opened 1
        qor_apply_profile_dividers $profile_row
        reset_timing
        read_xdc -no_add $profile_xdc
        update_timing

        set exceptions_file [file join $report_dir final_hold_exceptions.rpt]
        report_exceptions -write_valid_exceptions -file $exceptions_file
        set exceptions_stream [open $exceptions_file r]
        set exceptions_text [read $exceptions_stream]
        close $exceptions_stream
        if {[regexp -nocase {(^|\n)[ \t]*set_min_delay([ \t]|$)} $exceptions_text]} {
            error "$profile_name final check still contains a temporary set_min_delay exception"
        }

        set path_limit [dict get $policy collection_limit]
        set all_hold_paths [get_timing_paths -quiet -hold -no_report_unconstrained \
            -max_paths $path_limit -nworst 1]
        if {[llength $all_hold_paths] == 0 || [llength $all_hold_paths] >= $path_limit} {
            error "$profile_name final hold summary is empty or reached the collection cap"
        }
        set whs 1.0e30
        foreach path $all_hold_paths {
            set slack [get_property SLACK $path]
            if {$slack eq {} || ![string is double -strict $slack]} {
                error "$profile_name final hold path has no numeric slack"
            }
            if {$slack < $whs} { set whs $slack }
        }
        set route_detour_metric_count [evip_hold_measure_route_detours \
            $route_detour_manifest [file join $report_dir route_detour_metrics.tsv] $path_limit]

        set slack_limit [dict get $policy candidate_slack_limit_ns]
        set queried_candidates [get_timing_paths -quiet -hold -no_report_unconstrained \
            -slack_lesser_than $slack_limit -max_paths $path_limit -nworst $path_limit]
        if {[llength $queried_candidates] >= $path_limit} {
            error "$profile_name final hold candidate collection reached its cap ($path_limit)"
        }
        set candidates {}
        foreach path $queried_candidates {
            if {[get_property SLACK $path] < $slack_limit} { lappend candidates $path }
        }
        set candidate_count [llength $candidates]
        set minimum_candidate_slack "none"
        set paths_stream [open $paths_file w]
        puts $paths_stream "startpoint_pin\tendpoint_pin\tdata_delay_ns\tslack_ns\tlaunch_clock\tcapture_clock"
        foreach path $candidates {
            set slack [get_property SLACK $path]
            set data_delay [get_property DATAPATH_DELAY $path]
            set start_pin [get_property STARTPOINT_PIN $path]
            set end_pin [get_property ENDPOINT_PIN $path]
            set launch_clock [get_property STARTPOINT_CLOCK $path]
            set capture_clock [get_property ENDPOINT_CLOCK $path]
            foreach {label value} [list slack $slack data_delay $data_delay startpoint $start_pin endpoint $end_pin] {
                if {$value eq {}} { error "$profile_name final candidate lacks $label" }
            }
            if {![string is double -strict $slack] || ![string is double -strict $data_delay]} {
                error "$profile_name final candidate has nonnumeric timing values"
            }
            if {$minimum_candidate_slack eq "none" || $slack < $minimum_candidate_slack} {
                set minimum_candidate_slack $slack
            }
            puts $paths_stream "$start_pin\t$end_pin\t[format %.6f $data_delay]\t[format %.6f $slack]\t$launch_clock\t$capture_clock"
        }
        close $paths_stream

        # Preserve every repair pass's endpoint set. A later profile's
        # phys_opt can change paths optimized earlier in this sweep; the final
        # common-checkpoint check must prove all historically targeted paths
        # remain timed under the original profile constraints.
        set repair_targets [dict create]
        set sweep_root [file join $report_dir sweeps]
        for {set sweep_index 1} {$sweep_index <= $history_sweep_count} {incr sweep_index} {
            set sweep_dir [file join $sweep_root [format "sweep_%02d" $sweep_index]]
            set history_path [file join $sweep_dir hold_targets.tsv]
            if {![file isdirectory $sweep_dir] || ![file isfile $history_path]} {
                error "Missing archived hold target table: $history_path"
            }
            set history_stream [open $history_path r]
            set header [gets $history_stream]
            if {$header ne "from_pin\tto_pin\ttarget_ns\tpath_count\tlaunch_clocks\tcapture_clocks"} {
                close $history_stream
                error "Unexpected hold target table header: $history_path"
            }
            while {[gets $history_stream line] >= 0} {
                if {[string trim $line] eq {}} { continue }
                set fields [split $line "\t"]
                if {[llength $fields] < 2} {
                    close $history_stream
                    error "Malformed target row in $history_path"
                }
                set from_name [lindex $fields 0]
                set to_name [lindex $fields 1]
                set launch_clocks [split [lindex $fields 4] ,]
                set capture_clocks [split [lindex $fields 5] ,]
                set key "$from_name|$to_name"
                set sweep_name [file tail $sweep_dir]
                if {[dict exists $repair_targets $key]} {
                    set record [dict get $repair_targets $key]
                    if {[lsearch -exact [dict get $record sweeps] $sweep_name] < 0} {
                        dict lappend record sweeps $sweep_name
                    }
                    foreach {clock_field clocks} [list launch_clocks $launch_clocks capture_clocks $capture_clocks] {
                        set existing [dict get $record $clock_field]
                        foreach clock $clocks {
                            if {$clock ne {} && [lsearch -exact $existing $clock] < 0} {
                                lappend existing $clock
                            }
                        }
                        dict set record $clock_field $existing
                    }
                    dict set repair_targets $key $record
                } else {
                    dict set repair_targets $key [dict create from $from_name to $to_name sweeps [list $sweep_name] \
                        launch_clocks $launch_clocks capture_clocks $capture_clocks]
                }
            }
            close $history_stream
        }
        set repair_targets_file [file join $report_dir final_hold_repair_targets.tsv]
        set repair_targets_stream [open $repair_targets_file w]
        puts $repair_targets_stream "from_pin\tto_pin\trepair_sweeps\texpected_launch_clocks\texpected_capture_clocks\tobserved_launch_clocks\tobserved_capture_clocks\ttimed_path_count\tsegmented_path_count\tclock_mismatch_path_count"
        set timed_repair_target_count 0
        set missing_repair_target_count 0
        set repair_path_segmentation_count 0
        set repair_clock_mismatch_count 0
        set repair_target_collection_complete 1
        set repair_path_limit [dict get $policy collection_limit]
        dict for {key record} $repair_targets {
            set from_name [dict get $record from]
            set to_name [dict get $record to]
            set from_pin [get_pins -quiet $from_name]
            set to_pin [get_pins -quiet $to_name]
            set timed_paths 0
            set segmented_paths 0
            set clock_mismatch_paths 0
            set observed_launch_clocks [dict create]
            set observed_capture_clocks [dict create]
            if {[llength $from_pin] == 1 && [llength $to_pin] == 1} {
                set paths [get_timing_paths -quiet -hold -no_report_unconstrained \
                    -from $from_pin -to $to_pin -max_paths $repair_path_limit -nworst $repair_path_limit]
                if {[llength $paths] >= $repair_path_limit} { set repair_target_collection_complete 0 }
                foreach path $paths {
                    set launch_clock [get_property STARTPOINT_CLOCK $path]
                    set capture_clock [get_property ENDPOINT_CLOCK $path]
                    if {$launch_clock ne {}} { dict set observed_launch_clocks $launch_clock 1 }
                    if {$capture_clock ne {}} { dict set observed_capture_clocks $capture_clock 1 }
                    if {$launch_clock eq {} || $capture_clock eq {} ||
                        [get_property STARTPOINT_PIN $path] eq {} ||
                        [get_property ENDPOINT_PIN $path] eq {}} {
                        incr segmented_paths
                        incr repair_path_segmentation_count
                    } elseif {[lsearch -exact [dict get $record launch_clocks] $launch_clock] < 0 ||
                        [lsearch -exact [dict get $record capture_clocks] $capture_clock] < 0} {
                        incr clock_mismatch_paths
                        incr repair_clock_mismatch_count
                    }
                }
                set timed_paths [llength $paths]
            }
            if {$timed_paths == 0} {
                incr missing_repair_target_count
            } else {
                incr timed_repair_target_count
            }
            puts $repair_targets_stream "$from_name\t$to_name\t[join [dict get $record sweeps] ,]\t[join [dict get $record launch_clocks] ,]\t[join [dict get $record capture_clocks] ,]\t[join [lsort [dict keys $observed_launch_clocks]] ,]\t[join [lsort [dict keys $observed_capture_clocks]] ,]\t$timed_paths\t$segmented_paths\t$clock_mismatch_paths"
        }
        close $repair_targets_stream
        set repair_targets_sha256 [evip_hold_file_sha256 $repair_targets_file]
        set all_repair_targets_timed [expr {$missing_repair_target_count == 0 && $repair_path_segmentation_count == 0 && $repair_clock_mismatch_count == 0}]
        if {$minimum_candidate_slack eq "none"} {
            set minimum_candidate_slack_value "none"
        } else {
            set minimum_candidate_slack_value [format %.6f $minimum_candidate_slack]
        }
        evip_hold_write_key_values $check_file [dict create \
            profile_name $profile_name \
            source_checkpoint_sha256 $canonical_checkpoint_sha256 \
            static_profile_xdc_sha256 [evip_hold_file_sha256 $profile_xdc] \
            candidate_slack_limit_ns $slack_limit \
            hold_whs_ns [format %.6f $whs] \
            candidate_path_count $candidate_count \
            candidate_collection_complete 1 \
            minimum_candidate_slack_ns $minimum_candidate_slack_value \
            temporary_set_min_delay_count 0 \
            repair_target_count [dict size $repair_targets] \
            final_timed_repair_target_count $timed_repair_target_count \
            final_missing_repair_target_count $missing_repair_target_count \
            final_repair_path_segmentation_count $repair_path_segmentation_count \
            final_repair_clock_mismatch_count $repair_clock_mismatch_count \
            final_repair_targets_timed $all_repair_targets_timed \
            final_repair_target_table_sha256 $repair_targets_sha256 \
            final_repair_target_collection_complete $repair_target_collection_complete \
            route_detour_metric_count $route_detour_metric_count]
    } result options]
    if {$opened} { catch {close_design} }
    if {$failure} { return -options $options $result }
    return [dict create profile_name $profile_name candidate_path_count $candidate_count hold_whs_ns [format %.6f $whs]]
}

proc evip_hold_read_profile_rows {manifest_path} {
    set stream [open $manifest_path r]
    set rows {}
    while {[gets $stream line] >= 0} {
        if {[string trim $line] eq {}} { continue }
        set row [split $line "\t"]
        if {[llength $row] != 15} { close $stream; error "Malformed timing profile row: $line" }
        lappend rows $row
    }
    close $stream
    if {[llength $rows] != 5} { error "Expected five static profile rows, found [llength $rows]" }
    return $rows
}

proc evip_hold_profile_pass {checkpoint report_dir runtime_xdc profile_rows profile_name sweep sweep_dir policy} {
    set checkpoint [file normalize $checkpoint]
    set report_dir [file normalize $report_dir]
    set runtime_xdc [file normalize $runtime_xdc]
    set sweep_dir [file normalize $sweep_dir]
    set profile_row {}
    foreach row $profile_rows {
        if {[lindex $row 1] eq $profile_name} { set profile_row $row }
    }
    if {$profile_row eq {}} { error "Unknown static hold profile: $profile_name" }

    set profile_dir [file join $report_dir hold_profiles $profile_name]
    file mkdir $profile_dir
    set profile_xdc [file join $profile_dir static_profile.xdc]

    set prepared_dcp "$checkpoint.$profile_name.sweep_$sweep.tmp.dcp"
    open_checkpoint $checkpoint
    qor_generate_static_profile_xdc $runtime_xdc $profile_xdc [lindex $profile_row 5] $profile_name [qor_clkinsel_inverted]
    qor_apply_profile_dividers $profile_row
    reset_timing
    read_xdc -no_add $profile_xdc
    update_timing
    qor_check_static_clocks $profile_row
    write_checkpoint -force $prepared_dcp
    close_design
    file rename -force $prepared_dcp $checkpoint

    set audit [evip_hold_optimize_routed_checkpoint $checkpoint $profile_dir $policy]
    file mkdir $sweep_dir
    foreach name {
        static_profile.xdc hold_audit.tsv hold_candidates.tsv hold_targets.tsv original_timing_constraints.xdc
        temporary_hold_exceptions.rpt valid_exceptions_after_cleanup.xdc exceptions_after_cleanup.rpt
    } {
        file copy -force [file join $profile_dir $name] [file join $sweep_dir $name]
    }
    return $audit
}

proc evip_hold_verify_common_checkpoint {checkpoint report_dir runtime_xdc route_static_xdc profile_rows route_profile_name policy sweep_count route_detour_manifest} {
    set checkpoint [file normalize $checkpoint]
    set report_dir [file normalize $report_dir]
    set runtime_xdc [file normalize $runtime_xdc]
    set route_static_xdc [file normalize $route_static_xdc]
    set route_profile {}
    foreach row $profile_rows {
        if {[lindex $row 1] eq $route_profile_name} { set route_profile $row }
    }
    if {$route_profile eq {}} { error "Canonical route profile is missing: $route_profile_name" }

    # Normalize the checkpoint constraints before computing the common source
    # identity; all subsequent profile checks are read-only views of this DCP.
    set restored_dcp "$checkpoint.route_profile_verify.tmp.dcp"
    open_checkpoint $checkpoint
    qor_apply_profile_dividers $route_profile
    reset_timing
    read_xdc -no_add $route_static_xdc
    update_timing
    report_utilization -file [file join $report_dir hold_util_after.rpt]
    write_checkpoint -force $restored_dcp
    close_design
    file rename -force $restored_dcp $checkpoint
    set common_sha256 [evip_hold_file_sha256 $checkpoint]

    set total_candidates 0
    foreach row $profile_rows {
        set profile_name [lindex $row 1]
        set profile_dir [file join $report_dir hold_profiles $profile_name]
        set profile_xdc [file join $profile_dir static_profile.xdc]
        set check [evip_hold_verify_static_profile $checkpoint $profile_dir $row $profile_xdc $policy $common_sha256 $sweep_count $route_detour_manifest]
        incr total_candidates [dict get $check candidate_path_count]
    }
    evip_hold_write_key_values [file join $report_dir hold_profile_verify_summary.tsv] [dict create \
        final_common_checkpoint_sha256 $common_sha256 \
        final_profile_check_count [llength $profile_rows] \
        final_profile_candidate_count $total_candidates \
        profile_sweeps_run $sweep_count]
    puts "EVIP_HOLD_PROFILE_VERIFY_RESULT: profiles=[llength $profile_rows] final_candidates=$total_candidates checkpoint_sha256=$common_sha256"
    return [dict create final_profile_candidate_count $total_candidates final_common_checkpoint_sha256 $common_sha256]
}
