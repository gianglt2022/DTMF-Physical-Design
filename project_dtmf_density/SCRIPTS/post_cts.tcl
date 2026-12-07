# Run separately after make cts.
source SCRIPTS/setup.tcl
source SCRIPTS/flow_procs.tcl

set var(stage) post_cts
read_db $var(dbs)/cts.db
set report_dir $var(reports)/$var(stage)
file mkdir $report_dir

time_design -post_cts -setup -hold
opt_design -post_cts
time_design -post_cts -setup -hold
opt_design -post_cts -setup -hold
time_design -post_cts -setup -hold
opt_design -post_cts -drv
time_design -post_cts -setup -hold
set_db opt_fix_hold_allow_setup_tns_degradation false
time_design -post_cts -setup -hold
opt_design -post_cts -setup -hold
time_design -post_cts -setup -hold
