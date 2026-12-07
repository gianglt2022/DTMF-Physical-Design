# Place
source SCRIPTS/setup.tcl
source SCRIPTS/flow_procs.tcl

set var(stage) "place"

file mkdir $var(reports)/$var(stage)
read_db $var(dbs)/floorplan.db
set_db design_flow_effort $var(design_flow_effort)

# -------------------
#
set STEP "CHECK_INPUTS"
update_metric_definition -name power.leakage -precision 6
if {[llength [info commands update_metric]]} {
  update_metric -format text -table summary_qor_t -metric power.total -title {Total Power (mW)}
  update_metric -format text -table summary_qor_t -metric timing.hold.wns -title {WNS (H)}
  update_metric -format text -table summary_qor_t -metric timing.hold.tns -title {TNS (H)}
}

set_db timing_report_fields {instance cell arc edge flags fanout load transition delay incr_delay arrival user_derate net}
redirect $var(reports)/$var(stage)/${STEP}.floorplan.rpt -tee { check_floorplan }
redirect $var(reports)/$var(stage)/${STEP}.shorts.rpt -tee { check_drc -check_short_only }
redirect $var(reports)/$var(stage)/${STEP}.place.rpt -tee { check_design -type place }

set_analysis_view -setup default_analysis_view_setup -hold default_analysis_view_hold
set_db timing_analysis_type ocv
set_db timing_analysis_cppr both
set_db design_bottom_routing_layer $var(route_bottom_layer)
set_db design_top_routing_layer $var(route_top_layer)

# -------------------
set STEP "READSCAN"
read_def $var(scan_def)
trace_scan
redirect [set rpt $var(reports)/$var(stage)/${STEP}.chains.rpt] -tee "report_scan_chain -out_file $rpt"
redirect $var(reports)/$var(stage)/${STEP}.cells.rpt -tee { report_scan_cells }
redirect $var(reports)/$var(stage)/${STEP}.verify.rpt -tee { verify_scan }

set_db place_global_timing_effort high
set_db place_global_cong_effort low
set_db place_global_uniform_density true
set_db place_global_max_density 0.70
set_dont_use $var(dont_use_cells) true

# -------------------------------------
set STEP "PLACEOPT"
set_db place_global_reorder_scan true
place_opt_design

redirect [set rpt $var(reports)/$var(stage)/${STEP}.chains.rpt] \
   -tee "report_scan_chain -out_file $rpt"
redirect $var(reports)/$var(stage)/${STEP}.check_place.rpt -tee { check_place }
place_detail
route_early_global

redirect $var(reports)/$var(stage)/${STEP}.congestion.rpt -tee { report_congestion -overflow -hotspot }

# -------------------------------------
set STEP "SCANREORDER"
reorder_scan
redirect [set rpt $var(reports)/$var(stage)/${STEP}.chains.rpt] \
   -tee "report_scan_chain -out_file $rpt"
place_detail
route_early_global

# -------------------------------------
set STEP "POSTPLACEOPT"
opt_design -pre_cts
route_early_global

# -------------------------------------
set STEP "TIECELLS"
set_db add_tieoffs_max_fanout 10
set_db add_tieoffs_max_distance 20
set_db add_tieoffs_cells {TIEHI TIELO}
redirect $var(reports)/$var(stage)/tieoffs.rpt -tee { add_tieoffs }

# -------------------------
check_place
place_detail
opt_design -pre_cts
opt_design -pre_cts -drv
route_early_global
redirect [set rpt $var(reports)/$var(stage)/final_chains.rpt] -tee "report_scan_chain -out_file $rpt"
redirect $var(reports)/$var(stage)/final_verify.rpt -tee { verify_scan }
redirect $var(reports)/$var(stage)/final_check_design_cts.rpt -tee { check_design -type cts }
redirect $var(reports)/$var(stage)/ideal_hold_timing.rpt -tee {
  time_design -pre_cts -hold -report_dir $var(reports)/$var(stage) -report_prefix ${var(stage)}_ideal_hold
}
foreach {metric title} {
  timing.hold.feps                {Hold FEPS}
  route.overflow.horizontal       {H Overflow}
  route.overflow.vertical         {V Overflow}
  design.congestion.hotspot.max    {Max Hotspot}
  design.congestion.hotspot.total  {Total Hotspot}
} {
  update_metric -format text -table summary_qor_t -metric $metric -title $title
}
save_stage $var(stage)
