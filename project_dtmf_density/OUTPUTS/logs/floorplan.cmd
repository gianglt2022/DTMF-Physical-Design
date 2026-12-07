#######################################################
#                                                     
#  Innovus Command Logging File                     
#  Created on Mon Dec  7 12:02:58 2026                
#                                                     
#######################################################

#@(#)CDS: Innovus v25.12-s079_1 (64bit) 11/18/2025 12:56 (Linux 4.18.0-305.el8.x86_64)
#@(#)CDS: NanoRoute 25.12-s079_1 NR251112-0044/25_12-UB (database version 18.20.680) {superthreading v2.20}
#@(#)CDS: AAE 25.12-s028 (64bit) 11/18/2025 (Linux 4.18.0-305.el8.x86_64)
#@(#)CDS: CTE 25.12-s024_1 () Nov 12 2025 02:41:04 ( )
#@(#)CDS: SYNTECH 25.12-s006_1 () Oct 30 2025 11:18:17 ( )
#@(#)CDS: CPE v25.12-s020
#@(#)CDS: IQuantus/TQuantus 24.1.0-s365 (64bit) Mon Oct 13 00:44:28 PDT 2025 (Linux 4.18.0-305.el8.x86_64)

#@ source SCRIPTS/floorplan.tcl
#@ Begin verbose source (pre): source SCRIPTS/floorplan.tcl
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
set var(stage) "floorplan"
file mkdir $var(reports)/$var(stage)
read_db $var(dbs)/import.db
read_io_file $var(io_file)
set var(core2io) [expr {(1042 - $var(core_width)) / 2.0}]
create_floorplan -site $var(fp_site) -core_margins_by io \
  -core_size $var(core_width) $var(core_width) $var(core2io) $var(core2io) $var(core2io) $var(core2io)
add_io_fillers -cells $var(io_fillers) -prefix $var(io_filler_prefix)
set io_filler_count [sizeof_collection [get_db insts ${var(io_filler_prefix)}*] ]
redirect $var(reports)/$var(stage)/io_fillers.rpt -tee { \
  puts "Number of IO Pad Filler Cells: $io_filler_count" }
lassign [join [get_db current_design .core_bbox]] \
    core_left core_bottom core_right core_top
place_inst DTMF_INST/PLLCLK_INST \
    [expr {$core_left + 34.680}] [expr {$core_bottom + 22.200}] R0 -fixed
place_inst DTMF_INST/RAM_128x16_TEST_INST/RAM_128x16_INST \
    [expr {$core_right - 594.340}] [expr {$core_top - 378.590}] R0 -fixed
place_inst DTMF_INST/ARB_INST/ROM_512x16_0_INST \
    [expr {$core_right - 368.685}] [expr {$core_bottom + 0.200}] MX -fixed
place_inst DTMF_INST/RAM_256x16_TEST_INST/RAM_256x16_INST \
    [expr {$core_right - 598.740}] [expr {$core_top - 189.595}] R0 -fixed
require_core_containment $var(stage)
create_place_halo -halo_deltas {20 20 20 20} -all_blocks
deselect_obj -all
select_obj [get_db insts { \
  DTMF_INST/PLLCLK_INST \
  DTMF_INST/RAM_128x16_TEST_INST/RAM_128x16_INST \
  DTMF_INST/ARB_INST/ROM_512x16_0_INST \
  DTMF_INST/RAM_256x16_TEST_INST/RAM_256x16_INST \
}]
split_row -selected -halo 0
deselect_obj -all
finish_floorplan -fill_place_blockage soft 20.0
require_std_cell_capacity $var(stage)
connect_global_net $var(power_net) -type pg_pin -pin VDD -inst_base_name * -verbose
connect_global_net $var(gnd_net) -type pg_pin -pin VSS -inst_base_name * -verbose
connect_global_net $var(power_net) -type pg_pin -pin vdd! -inst_base_name * -verbose
connect_global_net $var(gnd_net) -type pg_pin -pin gnd! -inst_base_name * -verbose
set pg_nets [list $var(power_net) $var(gnd_net)]
add_rings -nets $pg_nets -type core_rings -follow core \
  -layer {top Metal5 bottom Metal5 left Metal6 right Metal6} \
  -width {top 8 bottom 8 left 8 right 8} \
  -spacing {top 1 bottom 1 left 1 right 1} \
  -offset {top 1 bottom 1 left 1 right 1}
add_stripes -nets $pg_nets -layer Metal6 -direction vertical \
  -width 8 -spacing 1 -set_to_set_distance 100 
route_special -connect {core_pin pad_pin pad_ring floating_stripe}
set pg_nets {VDD VSS}
set pg_macros [list \
  DTMF_INST/PLLCLK_INST \
  DTMF_INST/ARB_INST/ROM_512x16_0_INST \
  DTMF_INST/RAM_128x16_TEST_INST/RAM_128x16_INST \
  DTMF_INST/RAM_256x16_TEST_INST/RAM_256x16_INST \
]
set pg_halo 2.0
foreach m $pg_macros {
  set insts [get_db insts $m]
  if {[llength $insts] == 0} { continue }
  set bb [join [get_db [lindex $insts 0] .bbox]]
  if {[llength $bb] < 4} { continue }
  lassign $bb llx lly urx ury
  set area [list \
    [expr {$llx - $pg_halo}] [expr {$lly - $pg_halo}] \
    [expr {$urx + $pg_halo}] [expr {$ury + $pg_halo}]]
  foreach lay {Metal2 Via12 Via23} {
    catch {
      delete_routes -type special -obj_type wire -layer $lay \
        -shapes {corewire followpin} -nets $pg_nets -area $area
    }
    catch {
      delete_routes -type special -obj_type via -layer $lay \
        -shapes {corewire followpin} -nets $pg_nets -area $area
    }
  }
}
route_special -connect {floating_stripe} \
  -layer_change_range {Metal1(1) Metal6(6)} \
  -floating_stripe_target {pad_ring ring stripe ring_pin followpin} \
  -allow_jogging 1 -allow_layer_change 1 \
  -crossover_via_layer_range {Metal1(1) Metal6(6)} \
  -target_via_layer_range {Metal1(1) Metal6(6)}
route_special -connect {block_pin} \
  -layer_change_range {Metal5 Metal6} \
  -block_pin_layer_range {Metal5 Metal6} \
  -block_pin_target {ring stripe} \
  -allow_jogging 1 -allow_layer_change 1 -block_pin use_lef \
  -crossover_via_layer_range {Metal5(5) Metal6(6)} \
  -target_via_layer_range {Metal5(5) Metal6(6)}
redirect $var(reports)/$var(stage)/check_floorplan.rpt -tee { check_floorplan -report_density }
redirect $var(reports)/$var(stage)/shorts.rpt -tee { check_drc -check_short_only }
redirect $var(reports)/$var(stage)/place.rpt -tee { check_design -type place }
redirect $var(reports)/$var(stage)/check_timing_library_consistency.rpt -tee { check_timing_library_consistency }
write_db $var(dbs)/${var(stage)}.db
#@ End verbose source: SCRIPTS/floorplan.tcl
