# Finish

source SCRIPTS/setup.tcl
source SCRIPTS/flow_procs.tcl

set var(stage) "finish"

file mkdir $var(reports)/$var(stage)

# -------------------
set STEP "READINPUTS"
read_db $var(dbs)/routeopt.db
set_db si_delay_separate_on_data true
redirect $var(reports)/$var(stage)/${STEP}_time_design.rpt -tee { time_design -post_route -setup -hold}
redirect $var(reports)/$var(stage)/${STEP}_multi_cut.rpt -tee { report_route -multi_cut }
redirect $var(reports)/$var(stage)/${STEP}_filler_insts.rpt -tee { puts [llength [get_db insts *FILLER*]] }
redirect $var(reports)/$var(stage)/${STEP}_fillers.rpt -tee {
   foreach cell $var(filler_cells) {
     set insts [get_db insts -if {.base_cell.name == $cell}]
     puts "$cell: [llength $insts]"
   }
}

# -------------------
set STEP "MULTICUT"
set_db route_design_detail_post_route_swap_via true
set_db route_detail_post_route_swap_via multiCut

redirect $var(reports)/$var(stage)/${STEP}_via_opt.rpt -tee { route_design -via_opt }

redirect $var(reports)/$var(stage)/${STEP}_multi_cut.rpt -tee { report_route -multi_cut }
redirect $var(reports)/$var(stage)/${STEP}_drc.rpt -tee { check_drc -check_only regular }

redirect $var(reports)/$var(stage)/${STEP}_delete_empty_insts.rpt -tee { delete_empty_hinsts }
redirect $var(reports)/$var(stage)/${STEP}_time_design.rpt -tee { time_design -post_route -setup -hold}

write_db $var(dbs)/${STEP}.db

# -------------------
set STEP "WIRE_SPREAD"
set_db route_detail_post_route_swap_via false
set_db route_detail_post_route_spread_wire true
redirect $var(reports)/$var(stage)/${STEP}_wire_opt.rpt -tee {
  route_design -wire_opt
}
redirect $var(reports)/$var(stage)/${STEP}_time_after_spread.rpt -tee { time_design -post_route -setup -hold}
redirect $var(reports)/$var(stage)/${STEP}_fix_drv.rpt -tee {
  opt_design -post_route -drv
}
redirect $var(reports)/$var(stage)/${STEP}_time_design.rpt -tee { time_design -post_route -setup -hold}
redirect $var(reports)/$var(stage)/${STEP}_drc.rpt -tee { check_drc -check_only regular }
write_db $var(dbs)/${STEP}.db

# -------------------
set STEP "WIRE_WIDEN"
report_net_wires -file $var(reports)/$var(stage)/${STEP}_before_wires.rpt
if {[get_db route_rules NDR_DFM_GRID] eq ""} {
  create_route_rule -name NDR_DFM_GRID \
    -width {Metal2:Metal5 0.34 Metal6 0.530} -generate_via
}
set_db route_detail_post_route_spread_wire false
set_db route_detail_post_route_wire_widen_rule NDR_DFM_GRID
set_db route_detail_post_route_wire_widen widen
set_db route_detail_post_route_swap_via false
set_db route_detail_min_slack_for_opt_wire 0.010

redirect $var(reports)/$var(stage)/${STEP}_wireopt.rpt -tee {
  route_design -wire_opt
}
redirect $var(reports)/$var(stage)/${STEP}_time_after_widen.rpt -tee { time_design -post_route -setup -hold}

redirect $var(reports)/$var(stage)/${STEP}_fix_setup.rpt -tee {
  opt_design -post_route -setup -hold
}
redirect $var(reports)/$var(stage)/${STEP}_time_after_setup_fixing.rpt -tee { time_design -post_route -setup -hold}

report_net_wires -file $var(reports)/$var(stage)/${STEP}_after_wires.rpt
redirect $var(reports)/$var(stage)/${STEP}_drc.rpt -tee { check_drc -check_only regular }

write_db $var(dbs)/${STEP}.db

# -------------------
set STEP "FILLERS"
redirect $var(reports)/$var(stage)/${STEP}_filler.rpt -tee { check_filler }
redirect $var(reports)/$var(stage)/${STEP}_filler_insts.rpt -tee { puts [llength [get_db insts *FILLER*]] }
redirect $var(reports)/$var(stage)/${STEP}_fillers.rpt -tee {
   foreach cell $var(filler_cells) {
     set insts [get_db insts -if {.base_cell.name == $cell}]
     puts "$cell: [llength $insts]"
   }
}

# -------------------
set STEP "DMI"
redirect $var(reports)/$var(stage)/${STEP}_time_design_before.rpt -tee { time_design -post_route -setup -hold}

redirect $var(reports)/$var(stage)/${STEP}_add_metal_fill.rpt \
  -tee { add_metal_fill -timing_aware sta }

report_metal_fill -out_file $var(reports)/$var(stage)/${STEP}_metal_fill.rpt 
redirect $var(reports)/$var(stage)/${STEP}_drc.rpt -tee { check_drc -check_only regular }
redirect $var(reports)/$var(stage)/${STEP}_time_design.rpt -tee { time_design -post_route -setup -hold}
write_db $var(dbs)/${STEP}.db

# -------------------
create_snapshot -name $var(stage) -categories design
save_stage $var(stage)
