# CTS

source SCRIPTS/setup.tcl
source SCRIPTS/flow_procs.tcl

set var(stage) "cts"

file mkdir $var(reports)/$var(stage)
read_db $var(dbs)/place.db

# -------------------
set STEP "CHECK_INPUTS"
set_analysis_view -setup default_analysis_view_setup -hold default_analysis_view_hold
set_db timing_analysis_type ocv
set_db timing_analysis_cppr both

redirect $var(reports)/$var(stage)/${STEP}_check_design_cts.rpt -tee { check_design -type cts }
redirect $var(reports)/$var(stage)/${STEP}_clocks.rpt -tee { report_clocks }

if { [llength [get_db nets -if .is_ideal]] } {
  set_interactive_constraint_modes [all_constraint_modes -active]
  reset_ideal_network [all_inputs]
  reset_ideal_network [all_outputs]
  reset_ideal_network [get_nets -hierarchical *]
}
set ideal_nets [filter_collection [get_nets *] {is_ideal == true}]
foreach_in_collection net $ideal_nets {
  set netName [get_object_name $net]
  puts $netName
  puts "Error: $netName is ideal"
}

# -------------------
set STEP "CTS_SPEC"
file mkdir $var(reports)/$var(stage)

set_db cts_buffer_cells $var(cts_buf)
set_db cts_inverter_cells $var(cts_inv)
set_db cts_logic_cells $var(cts_logic)

set_db cts_timing_connectivity_based_skew_groups clock_false_path
set_db cts_timing_connectivity_based_skew_groups_balance_master_clocks true
set_db cts_target_max_transition_time_trunk $var(cts_max_transition_trunk)
set_db cts_target_max_transition_time_leaf $var(cts_max_transition_leaf) 
set_db opt_useful_skew $var(cts_useful_skew)
set_db opt_useful_skew_post_route $var(cts_useful_skew_post_route)
set_db cts_target_skew $var(cts_target_skew)

create_clock_tree_spec -out_file $var(cts_spec)

# Make edits to ccopt.spec as needed
source $var(cts_spec)
commit_clock_tree_route_attributes -verbose

get_db add_route_vias_auto
set_db add_route_vias_auto true
create_route_rule -name CLOCK_NDR \
  -width_multiplier {Metal3:Metal6 2} \
  -spacing_multiplier {Metal3:Metal6 2} \
  -generate_via
create_route_type -name leaf_clock_rule \
  -route_rule CLOCK_NDR \
  -top_preferred_layer Metal3 \
  -bottom_preferred_layer Metal2
create_route_type -name trunk_clock_rule \
  -route_rule CLOCK_NDR \
  -top_preferred_layer Metal6 \
  -bottom_preferred_layer Metal3
create_route_type -name top_clock_rule \
  -route_rule CLOCK_NDR \
  -top_preferred_layer Metal6 \
  -bottom_preferred_layer Metal5
create_route_type -name trunk_clock_shielded_rule \
  -route_rule CLOCK_NDR \
  -top_preferred_layer Metal6 \
  -bottom_preferred_layer Metal5 \
  -shield_net VSS
set_db cts_route_type_leaf  leaf_clock_rule
set_db cts_route_type_trunk trunk_clock_rule
set_db cts_route_type_top   top_clock_rule
set_db route_design_detail_use_multi_cut_via_effort high
redirect $var(reports)/$var(stage)/${STEP}_clock_tree_route_attributes.rpt -tee { commit_clock_tree_route_attributes -verbose }
redirect $var(reports)/$var(stage)/${STEP}_check_design_cts.rpt -tee { check_design -type cts }
redirect $var(reports)/$var(stage)/${STEP}_clocks.rpt -tee { report_clocks }
redirect $var(reports)/$var(stage)/${STEP}_route_type_constraints.rpt -tee {
  report_route_type_constraints -summary
}

set_db extract_rc_engine pre_route
report_cts_settings $STEP

# ------------------------------------
set STEP "CTS_BUILD_TREES"
clock_opt_design -report_dir $var(reports)/$var(stage) -report_prefix $STEP

set_interactive_constraint_modes [all_constraint_modes -active]
set_propagated_clock [all_clocks]
redirect $var(reports)/$var(stage)/${STEP}_propagated_clocks.rpt -tee {
  puts [get_propagated_clock -clock [all_clocks]]
}
report_step_clocks $STEP
redirect $var(reports)/$var(stage)/${STEP}_time_design.rpt -tee { time_design -post_cts -setup -hold }

# -------------------------------------------
set STEP "POSTCTS_FIX_SETUP"
opt_design -post_cts
opt_design -incremental -post_cts -setup
redirect $var(reports)/$var(stage)/${STEP}_time_design.rpt -tee { time_design -post_cts -setup -hold }

# -------------------------------------------
set STEP "POSTCTS_FIX_HOLD"
set_db opt_fix_hold_verbose true
opt_design -post_cts -hold
opt_design -incremental -post_cts -hold
redirect $var(reports)/$var(stage)/${STEP}_time_design.rpt -tee { time_design -post_cts -setup -hold }

# --- FINAL REPORTS AND HANDOFF ---
report_step_clocks $var(stage)
redirect $var(reports)/$var(stage)/check_place.rpt -tee { check_place }

save_stage $var(stage)
