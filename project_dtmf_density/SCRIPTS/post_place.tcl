# Run separately after make place.
source SCRIPTS/setup.tcl
source SCRIPTS/flow_procs.tcl

set var(stage) post_place
read_db $var(dbs)/place.db
set report_dir $var(reports)/$var(stage)
file mkdir $report_dir

# Add any trial placement fixes here, then refresh the congestion estimate.
route_early_global

check_place
place_detail
check_place
route_early_global

check_floorplan -report_density

report_congestion -overflow -hotspot -num_hotspot 20 
get_db place_global_cong_effort
set_db place_global_cong_effort medium
opt_design -pre_cts
route_early_global
report_congestion -overflow -hotspot -num_hotspot 20 

# Optional experiments. Set hotspot_box to {llx lly urx ury} in microns.
# create_place_blockage -help
# create_place_blockage -type partial -density 60 -rects [list $hotspot_box]
# create_place_halo -help
# create_route_blockage -help
#
# Try a density target, then repeat optimization and congestion analysis.
# set_db place_global_max_density 0.70
# opt_design -pre_cts
# route_early_global
# report_congestion -overflow -hotspot -num_hotspot 20
