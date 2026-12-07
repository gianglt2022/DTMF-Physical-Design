#######################################################
#                                                     
#  Innovus Command Logging File                     
#  Created on Mon Dec  7 12:02:07 2026                
#                                                     
#######################################################

#@(#)CDS: Innovus v25.12-s079_1 (64bit) 11/18/2025 12:56 (Linux 4.18.0-305.el8.x86_64)
#@(#)CDS: NanoRoute 25.12-s079_1 NR251112-0044/25_12-UB (database version 18.20.680) {superthreading v2.20}
#@(#)CDS: AAE 25.12-s028 (64bit) 11/18/2025 (Linux 4.18.0-305.el8.x86_64)
#@(#)CDS: CTE 25.12-s024_1 () Nov 12 2025 02:41:04 ( )
#@(#)CDS: SYNTECH 25.12-s006_1 () Oct 30 2025 11:18:17 ( )
#@(#)CDS: CPE v25.12-s020
#@(#)CDS: IQuantus/TQuantus 24.1.0-s365 (64bit) Mon Oct 13 00:44:28 PDT 2025 (Linux 4.18.0-305.el8.x86_64)

#@ source SCRIPTS/import.tcl
#@ Begin verbose source (pre): source SCRIPTS/import.tcl
#@ source SCRIPTS/setup.tcl
#@ Begin verbose source SCRIPTS/setup.tcl (pre)
global var
set var(reports) OUTPUTS/reports
set var(logs) OUTPUTS/logs
set var(dbs) dbs
set var(design_top) DTMF_CHIP
set var(vclk1_period) 5.5
set var(max_fanout) 50
set var(design_flow_effort) standard
set var(false_path_data_io) 0
set var(core_width) 840
set var(pdk_root) pdks/tsmc18_1p6m
set var(lef_files) [list \
  [file join $var(pdk_root) pnr_tech_files tech.lef] \
  [file join $var(pdk_root) abstracts stdcells.lef] \
  [file join $var(pdk_root) abstracts pads.lef] \
  [file join $var(pdk_root) abstracts macros.lef] \
]
set var(netlist)   INPUTS/netlist/dtmf_chip.v
set var(mmmc_file) INPUTS/constraints/dtmf.mmmc
set var(power_net) VDD
set var(gnd_net)   VSS
set var(io_file)      INPUTS/fp/dtmf.io
set var(fp_site)      tsm3site
set var(io_fillers) {PFEED50 PFEED35 PFEED20 PFEED10 PFEED5 PFEED2 PFEED1 PFEED01}
set var(io_filler_prefix) IOFILL
set var(scan_def) INPUTS/def/scan_input.def
set var(route_bottom_layer) 1
set var(route_top_layer)    6
set var(cts_buf) {
  CLKBUFX1 CLKBUFX12 CLKBUFX16 CLKBUFX2 CLKBUFX20
  CLKBUFX3 CLKBUFX4 CLKBUFX8 CLKBUFXL
}
set var(cts_inv) {
  CLKINVX1 CLKINVX12 CLKINVX16 CLKINVX2 CLKINVX20
  CLKINVX3 CLKINVX4 CLKINVX8 CLKINVXL
}
set var(cts_logic) {
  AND2X1 AND2X2 AND2X4 AND2XL
  MX2X1 MX2X2 MX2X4 MX2XL
  MXI2X1 MXI2X2 MXI2X4 MXI2XL
}
set var(cts_max_transition_trunk) 150ps
set var(cts_max_transition_leaf) 100ps
set var(cts_spec) "OUTPUTS/reports/cts/ccopt.spec"
set var(cts_useful_skew) "true"
set var(cts_useful_skew_post_route) "true"
set var(cts_target_skew) 0
set var(dont_use_cells) "*XL"
set var(input_activity) 0.2
set var(sequential_activity) 0.1
if {[llength [info commands set_default_switching_activity]]} {
set_default_switching_activity -input_activity $var(input_activity) -sequential_activity $var(sequential_activity)
}
set var(filler_cells) [list FILL1 FILL2 FILL4 FILL8 FILL16 FILL32 FILL64]
#@ End verbose source SCRIPTS/setup.tcl
#@ source SCRIPTS/flow_procs.tcl
#@ Begin verbose source SCRIPTS/flow_procs.tcl (pre)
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
#@ End verbose source SCRIPTS/flow_procs.tcl
set var(stage) "import"
file mkdir $var(dbs)
file mkdir $var(reports)
file mkdir $var(reports)/$var(stage)
file mkdir $var(logs)
set_db init_design_uniquify 1
set_db init_power_nets $var(power_net)
set_db init_ground_nets $var(gnd_net)
read_mmmc $var(mmmc_file)
#@ Begin verbose source INPUTS/constraints/dtmf.mmmc (pre)
#@ source [file normalize SCRIPTS/setup.tcl]
#@ Begin verbose source /data/tresemi/workspace/student_tresemi34/project_dtmf_density/SCRIPTS/setup.tcl (pre)
global var
set var(reports) OUTPUTS/reports
set var(logs) OUTPUTS/logs
set var(dbs) dbs
set var(design_top) DTMF_CHIP
set var(vclk1_period) 5.5
set var(max_fanout) 50
set var(design_flow_effort) standard
set var(false_path_data_io) 0
set var(core_width) 840
set var(pdk_root) pdks/tsmc18_1p6m
set var(lef_files) [list \
  [file join $var(pdk_root) pnr_tech_files tech.lef] \
  [file join $var(pdk_root) abstracts stdcells.lef] \
  [file join $var(pdk_root) abstracts pads.lef] \
  [file join $var(pdk_root) abstracts macros.lef] \
]
set var(netlist)   INPUTS/netlist/dtmf_chip.v
set var(mmmc_file) INPUTS/constraints/dtmf.mmmc
set var(power_net) VDD
set var(gnd_net)   VSS
set var(io_file)      INPUTS/fp/dtmf.io
set var(fp_site)      tsm3site
set var(io_fillers) {PFEED50 PFEED35 PFEED20 PFEED10 PFEED5 PFEED2 PFEED1 PFEED01}
set var(io_filler_prefix) IOFILL
set var(scan_def) INPUTS/def/scan_input.def
set var(route_bottom_layer) 1
set var(route_top_layer)    6
set var(cts_buf) {
  CLKBUFX1 CLKBUFX12 CLKBUFX16 CLKBUFX2 CLKBUFX20
  CLKBUFX3 CLKBUFX4 CLKBUFX8 CLKBUFXL
}
set var(cts_inv) {
  CLKINVX1 CLKINVX12 CLKINVX16 CLKINVX2 CLKINVX20
  CLKINVX3 CLKINVX4 CLKINVX8 CLKINVXL
}
set var(cts_logic) {
  AND2X1 AND2X2 AND2X4 AND2XL
  MX2X1 MX2X2 MX2X4 MX2XL
  MXI2X1 MXI2X2 MXI2X4 MXI2XL
}
set var(cts_max_transition_trunk) 150ps
set var(cts_max_transition_leaf) 100ps
set var(cts_spec) "OUTPUTS/reports/cts/ccopt.spec"
set var(cts_useful_skew) "true"
set var(cts_useful_skew_post_route) "true"
set var(cts_target_skew) 0
set var(dont_use_cells) "*XL"
set var(input_activity) 0.2
set var(sequential_activity) 0.1
if {[llength [info commands set_default_switching_activity]]} {
set_default_switching_activity -input_activity $var(input_activity) -sequential_activity $var(sequential_activity)
}
set var(filler_cells) [list FILL1 FILL2 FILL4 FILL8 FILL16 FILL32 FILL64]
#@ End verbose source /data/tresemi/workspace/student_tresemi34/project_dtmf_density/SCRIPTS/setup.tcl
set pdk $var(pdk_root)
set tm  [file join $pdk timing_models]
set nm  [file join $pdk noise_models]
set rcx [file join $pdk rc_tech_files]
create_library_set -name default_libset_max \
  -timing [list \
    [file join $tm rom_512x16A_slow_syn.lib] \
    [file join $tm tpz973gwc-lite_slow.lib] \
    [file join $tm ram_256x16A_slow_syn.lib] \
    [file join $tm ram_128x16A_slow_syn.lib] \
    [file join $tm slow.lib] \
    [file join $tm pllclk_slow.lib] \
  ] \
  -si [list [file join $nm slow.cdb]]
create_library_set -name default_libset_min \
  -timing [list \
    [file join $tm ram_256x16A_fast_syn.lib] \
    [file join $tm pllclk_fast.lib] \
    [file join $tm ram_128x16A_fast_syn.lib] \
    [file join $tm fast.lib] \
    [file join $tm rom_512x16A_fast_syn.lib] \
    [file join $tm tpz973gbc-lite_fast.lib] \
  ] \
  -si [list [file join $nm fast.cdb]]
create_timing_condition -name default_mapping_tc_max \
  -library_sets [list default_libset_max]
create_timing_condition -name default_mapping_tc_min \
  -library_sets [list default_libset_min]
create_rc_corner -name default_rc_corner_worst \
  -pre_route_res 1 \
  -post_route_res 1 \
  -pre_route_cap 1 \
  -post_route_cap 1 \
  -post_route_cross_cap 1 \
  -pre_route_clock_res 0 \
  -pre_route_clock_cap 0 \
  -qrc_tech [file join $rcx t018s6mm.tch]
create_delay_corner -name default_delay_corner_max \
  -timing_condition {default_mapping_tc_max} \
  -rc_corner default_rc_corner_worst
create_delay_corner -name default_delay_corner_min \
  -timing_condition {default_mapping_tc_min} \
  -rc_corner default_rc_corner_worst
create_delay_corner -name default_delay_corner_ocv \
  -early_timing_condition {default_mapping_tc_min} \
  -late_timing_condition {default_mapping_tc_max} \
  -rc_corner default_rc_corner_worst
create_constraint_mode -name default_constraint_mode \
  -sdc_files [list INPUTS/constraints/dtmf.sdc]
create_analysis_view -name default_analysis_view_setup \
  -constraint_mode default_constraint_mode \
  -delay_corner default_delay_corner_max
create_analysis_view -name default_analysis_view_hold \
  -constraint_mode default_constraint_mode \
  -delay_corner default_delay_corner_min
set_analysis_view \
  -setup [list default_analysis_view_setup] \
  -hold  [list default_analysis_view_hold]
#@ End verbose source INPUTS/constraints/dtmf.mmmc
read_physical -lef $var(lef_files)
read_netlist -top $var(design_top) $var(netlist)
init_design
#@ Begin verbose source /data/tresemi/workspace/student_tresemi34/project_dtmf_density/SCRIPTS/setup.tcl (pre)
global var
set var(reports) OUTPUTS/reports
set var(logs) OUTPUTS/logs
set var(dbs) dbs
set var(design_top) DTMF_CHIP
set var(vclk1_period) 5.5
set var(max_fanout) 50
set var(design_flow_effort) standard
set var(false_path_data_io) 0
set var(core_width) 840
set var(pdk_root) pdks/tsmc18_1p6m
set var(lef_files) [list \
  [file join $var(pdk_root) pnr_tech_files tech.lef] \
  [file join $var(pdk_root) abstracts stdcells.lef] \
  [file join $var(pdk_root) abstracts pads.lef] \
  [file join $var(pdk_root) abstracts macros.lef] \
]
set var(netlist)   INPUTS/netlist/dtmf_chip.v
set var(mmmc_file) INPUTS/constraints/dtmf.mmmc
set var(power_net) VDD
set var(gnd_net)   VSS
set var(io_file)      INPUTS/fp/dtmf.io
set var(fp_site)      tsm3site
set var(io_fillers) {PFEED50 PFEED35 PFEED20 PFEED10 PFEED5 PFEED2 PFEED1 PFEED01}
set var(io_filler_prefix) IOFILL
set var(scan_def) INPUTS/def/scan_input.def
set var(route_bottom_layer) 1
set var(route_top_layer)    6
set var(cts_buf) {
  CLKBUFX1 CLKBUFX12 CLKBUFX16 CLKBUFX2 CLKBUFX20
  CLKBUFX3 CLKBUFX4 CLKBUFX8 CLKBUFXL
}
set var(cts_inv) {
  CLKINVX1 CLKINVX12 CLKINVX16 CLKINVX2 CLKINVX20
  CLKINVX3 CLKINVX4 CLKINVX8 CLKINVXL
}
set var(cts_logic) {
  AND2X1 AND2X2 AND2X4 AND2XL
  MX2X1 MX2X2 MX2X4 MX2XL
  MXI2X1 MXI2X2 MXI2X4 MXI2XL
}
set var(cts_max_transition_trunk) 150ps
set var(cts_max_transition_leaf) 100ps
set var(cts_spec) "OUTPUTS/reports/cts/ccopt.spec"
set var(cts_useful_skew) "true"
set var(cts_useful_skew_post_route) "true"
set var(cts_target_skew) 0
set var(dont_use_cells) "*XL"
set var(input_activity) 0.2
set var(sequential_activity) 0.1
if {[llength [info commands set_default_switching_activity]]} {
set_default_switching_activity -input_activity $var(input_activity) -sequential_activity $var(sequential_activity)
}
set var(filler_cells) [list FILL1 FILL2 FILL4 FILL8 FILL16 FILL32 FILL64]
#@ End verbose source /data/tresemi/workspace/student_tresemi34/project_dtmf_density/SCRIPTS/setup.tcl
redirect $var(reports)/$var(stage)/structure.rpt -tee {
  puts "top=[get_db current_design .name]"
  puts "insts=[sizeof_collection [get_db insts]]"
  puts "ports=[sizeof_collection [get_db ports]]"
  puts "clocks=[sizeof_collection [get_db clocks]]"
  set um [get_db insts -if {.base_cell.name == "" || .base_cell == ""}]
  puts "unmapped=[sizeof_collection $um]"
  if {[sizeof_collection $um] > 0} {
    foreach name [get_db $um .name] {
      puts $name
    }
  }
}
redirect $var(reports)/$var(stage)/clocks.rpt -tee {
  report_clocks
}
redirect $var(reports)/$var(stage)/check_timing.rpt -tee { check_timing }
redirect $var(reports)/$var(stage)/check_timing_clock_expected.rpt -tee { check_timing -verbose -check_only {clock_expected} }
redirect $var(reports)/$var(stage)/check_timing_ideal_clock_waveform.rpt -tee { check_timing -verbose -check_only {ideal_clock_waveform} }
redirect $var(reports)/$var(stage)/check_timing_no_drive.rpt -tee { check_timing -verbose -check_only {no_drive} }
redirect $var(reports)/$var(stage)/check_timing_uncons.rpt -tee { check_timing -verbose -check_only {uncons_endpoint} }
set_analysis_view -setup default_analysis_view_setup -hold default_analysis_view_hold
#@ Begin verbose source /data/tresemi/workspace/student_tresemi34/project_dtmf_density/SCRIPTS/setup.tcl (pre)
global var
set var(reports) OUTPUTS/reports
set var(logs) OUTPUTS/logs
set var(dbs) dbs
set var(design_top) DTMF_CHIP
set var(vclk1_period) 5.5
set var(max_fanout) 50
set var(design_flow_effort) standard
set var(false_path_data_io) 0
set var(core_width) 840
set var(pdk_root) pdks/tsmc18_1p6m
set var(lef_files) [list \
  [file join $var(pdk_root) pnr_tech_files tech.lef] \
  [file join $var(pdk_root) abstracts stdcells.lef] \
  [file join $var(pdk_root) abstracts pads.lef] \
  [file join $var(pdk_root) abstracts macros.lef] \
]
set var(netlist)   INPUTS/netlist/dtmf_chip.v
set var(mmmc_file) INPUTS/constraints/dtmf.mmmc
set var(power_net) VDD
set var(gnd_net)   VSS
set var(io_file)      INPUTS/fp/dtmf.io
set var(fp_site)      tsm3site
set var(io_fillers) {PFEED50 PFEED35 PFEED20 PFEED10 PFEED5 PFEED2 PFEED1 PFEED01}
set var(io_filler_prefix) IOFILL
set var(scan_def) INPUTS/def/scan_input.def
set var(route_bottom_layer) 1
set var(route_top_layer)    6
set var(cts_buf) {
  CLKBUFX1 CLKBUFX12 CLKBUFX16 CLKBUFX2 CLKBUFX20
  CLKBUFX3 CLKBUFX4 CLKBUFX8 CLKBUFXL
}
set var(cts_inv) {
  CLKINVX1 CLKINVX12 CLKINVX16 CLKINVX2 CLKINVX20
  CLKINVX3 CLKINVX4 CLKINVX8 CLKINVXL
}
set var(cts_logic) {
  AND2X1 AND2X2 AND2X4 AND2XL
  MX2X1 MX2X2 MX2X4 MX2XL
  MXI2X1 MXI2X2 MXI2X4 MXI2XL
}
set var(cts_max_transition_trunk) 150ps
set var(cts_max_transition_leaf) 100ps
set var(cts_spec) "OUTPUTS/reports/cts/ccopt.spec"
set var(cts_useful_skew) "true"
set var(cts_useful_skew_post_route) "true"
set var(cts_target_skew) 0
set var(dont_use_cells) "*XL"
set var(input_activity) 0.2
set var(sequential_activity) 0.1
if {[llength [info commands set_default_switching_activity]]} {
set_default_switching_activity -input_activity $var(input_activity) -sequential_activity $var(sequential_activity)
}
set var(filler_cells) [list FILL1 FILL2 FILL4 FILL8 FILL16 FILL32 FILL64]
#@ End verbose source /data/tresemi/workspace/student_tresemi34/project_dtmf_density/SCRIPTS/setup.tcl
redirect $var(reports)/$var(stage)/timing.rpt -tee { report_timing -max_paths 5 }
redirect $var(reports)/$var(stage)/analysis_coverage.rpt -tee { report_analysis_coverage }
save_stage $var(stage)
#@ End verbose source: SCRIPTS/import.tcl
