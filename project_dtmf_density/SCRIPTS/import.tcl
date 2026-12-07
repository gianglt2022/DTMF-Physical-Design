# Import

source SCRIPTS/setup.tcl
source SCRIPTS/flow_procs.tcl

set var(stage) "import"

file mkdir $var(dbs)
file mkdir $var(reports)
file mkdir $var(reports)/$var(stage)
file mkdir $var(logs)


set_db init_design_uniquify 1
set_db init_power_nets $var(power_net)
set_db init_ground_nets $var(gnd_net)

read_mmmc $var(mmmc_file)
read_physical -lef $var(lef_files)
read_netlist -top $var(design_top) $var(netlist)

init_design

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
redirect $var(reports)/$var(stage)/timing.rpt -tee { report_timing -max_paths 5 }
redirect $var(reports)/$var(stage)/analysis_coverage.rpt -tee { report_analysis_coverage }

# ----
save_stage $var(stage)
# ----

