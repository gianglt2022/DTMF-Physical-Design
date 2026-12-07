# Routeopt

source SCRIPTS/setup.tcl
source SCRIPTS/flow_procs.tcl

set var(stage) "routeopt"

file mkdir $var(reports)/$var(stage)

# -------------------------------------
set STEP "READINPUTS"
read_db $var(dbs)/route.db
redirect $var(reports)/$var(stage)/${STEP}_time_design.rpt -tee { time_design -post_route -setup -hold}

# -------------------------------------
set STEP "POSTROUTE_FIX_SETUP"
set_db delaycal_enable_si false
set_db route_with_si_driven false

opt_design -post_route -report_prefix $STEP -report_dir $var(reports)/$var(stage)

redirect $var(reports)/$var(stage)/${STEP}_time_design.rpt -tee { time_design -post_route -setup -hold }
redirect $var(reports)/$var(stage)/${STEP}_timing.rpt -tee { report_timing}
redirect $var(reports)/$var(stage)/${STEP}_timing_full_clock.rpt -tee { report_timing -path_type full_clock }
write_db $var(dbs)/${STEP}.db

# -------------------
set STEP "POSTROUTE_FIX_HOLD"
set_db opt_fix_hold_verbose true
set_db opt_fix_hold_allow_setup_tns_degradation false
opt_design -post_route -hold -report_prefix ${STEP} -report_dir $var(reports)/$var(stage)
redirect $var(reports)/$var(stage)/${STEP}_time_design.rpt -tee { time_design -post_route -setup -hold }
redirect $var(reports)/$var(stage)/${STEP}_timing.rpt -tee { report_timing}
redirect $var(reports)/$var(stage)/${STEP}_timing_full_clock.rpt -tee { report_timing -path_type full_clock }
write_db $var(dbs)/${STEP}.db

# -------------------
set STEP "POSTROUTE_FIX_SI"
set_db si_delay_separate_on_data true
set_db opt_post_route_fix_si_transitions true
set_db opt_post_route_fix_glitch true
set_db extract_rc_coupled true
set_db delaycal_enable_si true
set_db timing_max_transition_use_si_transition true
set_db si_glitch_enable_report true

redirect $var(reports)/$var(stage)/${STEP}_time_design_before_fix.rpt -tee { time_design -post_route -setup -hold }
opt_design -post_route -setup -hold -report_prefix $STEP -report_dir $var(reports)/$var(stage)

redirect $var(reports)/$var(stage)/${STEP}_time_design.rpt -tee { time_design -post_route -setup -hold }
redirect $var(reports)/$var(stage)/${STEP}_timing.rpt -tee { report_timing }
redirect $var(reports)/$var(stage)/${STEP}_timing_full_clock.rpt -tee { report_timing -path_type full_clock }
write_db $var(dbs)/${STEP}.db

# -------------------
set STEP "POSTROUTE_FIX_DRV"
opt_design -post_route -drv -report_prefix $STEP -report_dir $var(reports)/$var(stage)
redirect $var(reports)/$var(stage)/${STEP}_time_design.rpt -tee { time_design -post_route -setup -hold }
redirect $var(reports)/$var(stage)/${STEP}_power.rpt -tee { report_power }
redirect $var(reports)/$var(stage)/${STEP}_area.rpt -tee { report_area }
write_db $var(dbs)/${STEP}.db

# -------------------
set STEP "POSTROUTE_POWER"
set_db opt_leakage_to_dynamic_ratio 0.1

set saved_metric_enable [get_db metric_enable]
set_db metric_enable false
opt_power -post_route
set_db metric_enable $saved_metric_enable

redirect $var(reports)/$var(stage)/${STEP}_time_design.rpt -tee { time_design -post_route -setup -hold }
redirect $var(reports)/$var(stage)/${STEP}_power.rpt -tee { report_power }
redirect $var(reports)/$var(stage)/${STEP}_area.rpt -tee { report_area }
write_db $var(dbs)/${STEP}.db

# -------------------
set STEP "POSTROUTE_AREA"
opt_area -hold_aware
redirect $var(reports)/$var(stage)/${STEP}_time_design.rpt -tee { time_design -post_route -setup -hold }
redirect $var(reports)/$var(stage)/${STEP}_power.rpt -tee { report_power }
redirect $var(reports)/$var(stage)/${STEP}_area.rpt -tee { report_area }
write_db $var(dbs)/${STEP}.db

# -------------------
redirect $var(reports)/$var(stage)/final_drc.rpt -tee { check_drc -check_only regular }
redirect $var(reports)/$var(stage)/final_connectivity.rpt -tee { check_connectivity -type regular }
report_step_clocks $var(stage)
save_stage $var(stage)

