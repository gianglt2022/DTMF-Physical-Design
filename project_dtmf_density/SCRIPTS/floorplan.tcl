# Baseline FP

source SCRIPTS/setup.tcl
source SCRIPTS/flow_procs.tcl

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
# Delete those lower special shapes over each macro, then heal stripes.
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

# Macro PG pins in a second pass, Metal5/Metal6 only — avoids stacking vias
# down onto Metal2/Via34 over RAM/ROM (those abstracts have dense lower OBS).
route_special -connect {block_pin} \
  -layer_change_range {Metal5 Metal6} \
  -block_pin_layer_range {Metal5 Metal6} \
  -block_pin_target {ring stripe} \
  -allow_jogging 1 -allow_layer_change 1 -block_pin use_lef \
  -crossover_via_layer_range {Metal5(5) Metal6(6)} \
  -target_via_layer_range {Metal5(5) Metal6(6)}

# ---------------------------------------------------------------------------
redirect $var(reports)/$var(stage)/check_floorplan.rpt -tee { check_floorplan -report_density }
redirect $var(reports)/$var(stage)/shorts.rpt -tee { check_drc -check_short_only }
redirect $var(reports)/$var(stage)/place.rpt -tee { check_design -type place }
redirect $var(reports)/$var(stage)/check_timing_library_consistency.rpt -tee { check_timing_library_consistency }

write_db $var(dbs)/${var(stage)}.db
