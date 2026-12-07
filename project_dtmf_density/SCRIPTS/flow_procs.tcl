proc require_std_cell_capacity {stage} {
    global var

    set density_report $var(reports)/$stage/check_floorplan.rpt
    redirect $density_report -tee { check_floorplan -report_density }

    set report_file [open $density_report r]
    set report_text [read $report_file]
    close $report_file
    if {![regexp -line {^\s*Pure std cell Density\s+([0-9]+(?:\.[0-9]+)?)\s*$} $report_text -> std_cell_density]} {
      puts stderr "ERROR: Standard-cell density missing from $density_report"
      exit 1
    }
    if {$std_cell_density > 1.0} {
      set utilization [format %.2f [expr {100.0 * $std_cell_density}]]
      puts stderr "ERROR: Standard-cell utilization is ${utilization}%, above 100%. See $density_report"
      exit 1
    }
}

proc require_core_containment {stage} {
    global var

    set report_dir $var(reports)/$stage
    file mkdir $report_dir
    redirect $report_dir/core_containment.rpt -tee {
        set core_box [join [get_db current_design .core_bbox]]
        lassign $core_box left bottom right top
        set tolerance 1.0e-6
        set violations 0

        foreach inst [get_db insts -if {.base_cell.base_class == core || .base_cell.base_class == block}] {
            if {[get_db $inst .place_status] eq "unplaced"} {
                continue
            }
            set box [join [get_db $inst .bbox]]
            lassign $box x1 y1 x2 y2
            if {$x1 < $left - $tolerance || $y1 < $bottom - $tolerance ||
                $x2 > $right + $tolerance || $y2 > $top + $tolerance} {
                puts "ERROR: [get_db $inst .name] has bbox {$box} outside core {$core_box}"
                incr violations
            }
        }

        puts "Core box: $core_box"
        puts "Placed core cells or macros outside the core: $violations"
        if {$violations > 0} {
            puts "ERROR: Core containment check failed."
        }
    }
    if {$violations > 0} {
        exit 1
    }
}

proc save_stage {stage} {
    global var
    if {$stage in {place cts route routeopt finish}} {
        require_core_containment $stage
    }
    write_db $var(dbs)/$stage.db
    report_step $stage

    set report_dir $var(reports)/$stage
    file mkdir $report_dir
    redirect $report_dir/gate_count.rpt -tee { report_gate_count }
    redirect $report_dir/clock_gates.rpt -tee { report_clock_gates }
    redirect $report_dir/congestion.rpt -tee { report_congestion -overflow -hotspot }
}

proc report_step {stage {report_dir ""}} {
    global var

    if {$report_dir eq ""} {
        set report_dir $var(reports)
    }

    switch -glob -- [string tolower $stage] {
        import* - floorplan* { set timing_args {-pre_place} }
        place* - post_place - *_placeopt* - *_postplace* - *_readinputs - *_ctsspec {
            set timing_args {-pre_cts}
        }
        cts* - *_cts - *postcts* { set timing_args {-post_cts -setup -hold} }
        route* - finish* - *_via_opt* - *_wire_spread* - *_wire_widen* -
        *_fillers* - *_drc_eco* - *_dmi* {
            set timing_args {-post_route -setup -hold}
        }
        default { error "No time_design mode for stage '$stage'" }
    }

    file mkdir $report_dir
    time_design {*}$timing_args -report_dir $report_dir -report_prefix $stage
    redirect $report_dir/$stage.area.rpt -tee { report_area }
    redirect $report_dir/$stage.power.rpt -tee { report_power }
    create_snapshot -name $stage -categories design
    report_metric -format text -out_file $report_dir/${stage}_metric.rpt
}

proc report_cts_settings {step} {
    global var

    set report_dir $var(reports)/$step
    file mkdir $report_dir
    redirect $report_dir/cts_settings.rpt -tee {
        foreach attr {
            cts_buffer_cells
            cts_inverter_cells
            cts_logic_cells
            cts_target_max_transition_time_trunk
            cts_target_max_transition_time_leaf
            cts_target_skew
            cts_route_type_leaf
            cts_route_type_trunk
            cts_route_type_top
        } {
            puts "$step: $attr = [get_db $attr]"
        }
    }
}

proc report_step_clocks {step} {
    global var

    set report_dir $var(reports)/$var(stage)
    file mkdir $report_dir
    redirect $report_dir/${step}_clocks.rpt -tee { report_clocks }
    redirect $report_dir/${step}_clock_trees.rpt -tee { report_clock_trees }
    redirect $report_dir/${step}_skew_groups.rpt -tee { report_skew_groups }
}
