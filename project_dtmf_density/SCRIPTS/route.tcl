# Route

source SCRIPTS/setup.tcl
source SCRIPTS/flow_procs.tcl

set var(stage) "route"

file mkdir $var(reports)/$var(stage)

read_db $var(dbs)/cts.db

# -------------------
set STEP "CHECK_INPUTS"
set_analysis_view -setup default_analysis_view_setup -hold default_analysis_view_hold
set_db timing_analysis_type ocv
set_db timing_analysis_cppr both
redirect $var(reports)/$var(stage)/${STEP}_check_design.rpt -tee { check_design -type route }

# -------------------
set STEP "ROUTE_SETUP"
reset_path_group -all
create_basic_path_group -expanded
redirect $var(reports)/$var(stage)/${STEP}_path_groups.rpt -tee { get_path_groups }
set_db design_bottom_routing_layer $var(route_bottom_layer)
set_db design_top_routing_layer    $var(route_top_layer)
set_db route_with_timing_driven    true
set_db route_with_si_driven        false
set_db route_detail_fix_antenna    true

# -------------------
set STEP "ROUTE_DESIGN"
route_design
write_db $var(dbs)/${STEP}.db

# -------------------
set STEP "ROUTE_FIX_DRC"
check_drc -check_only regular -limit -1
route_eco -fix_drc
check_drc -check_only regular -limit -1
#route_detail
set_db add_fillers_check_drc true
set_db add_fillers_keep_fixed true
set_db add_fillers_cells $var(filler_cells)
redirect $var(reports)/$var(stage)/${STEP}_add_fillers.rpt -tee { add_fillers -prefix FILLER }
redirect $var(reports)/$var(stage)/${STEP}_filler.rpt -tee { check_filler }

redirect $var(reports)/$var(stage)/${STEP}_filler_counts.rpt -tee {
   foreach cell $var(filler_cells) {
     set insts [get_db insts -if {.base_cell.name == $cell}]
     puts "$cell: [llength $insts]"
   }
}

# -------------------
redirect $var(reports)/$var(stage)/${STEP}_drc.rpt -tee { check_drc -check_only regular }
redirect $var(reports)/$var(stage)/${STEP}_connectivity.rpt -tee { check_connectivity -type regular }
get_db extract_rc_engine 
set_db extract_rc_engine post_route
set_db extract_rc_coupled false
set_db delaycal_enable_si false
report_step_clocks $var(stage)
save_stage $var(stage)
