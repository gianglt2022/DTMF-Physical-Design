#!/bin/tcsh
# Run one Stylus stage script under Innovus batch (Makefile helper).
#
# Usage:
#   ./run_stage.tcsh import
#   ./run_stage.tcsh floorplan
#   …
#   ./run_stage.tcsh finish

if ($#argv != 1) then
  echo "Usage: ./run_stage.tcsh <stage>"
  echo "  stages: import floorplan place cts route routeopt finish"
  exit 1
endif

set stage = "$argv[1]"
set tcl = "SCRIPTS/${stage}.tcl"

if (! -f "$tcl") then
  echo "ERROR: missing $tcl"
  exit 1
endif

set logs = `echo 'source SCRIPTS/setup.tcl; puts $var(logs)' | tclsh`
if ("$logs" == "") then
  echo "ERROR: could not read the log directory from SCRIPTS/setup.tcl"
  exit 1
endif

set db_dir = `echo 'source SCRIPTS/setup.tcl; puts $var(dbs)' | tclsh`
if ("$db_dir" == "") then
  echo "ERROR: could not read the database directory from SCRIPTS/setup.tcl"
  exit 1
endif

mkdir -p "$logs" OUTPUTS/reports "$db_dir"

set innovus_bin = `which innovus`
if ($status != 0 || "$innovus_bin" == "") then
  echo "ERROR: innovus not on PATH (source Cadence env first)"
  exit 1
endif

echo "========== RUN: $stage =========="
$innovus_bin -64 -stylus -batch -no_gui -files "$tcl" \
  -log "$logs/${stage}.log" -cmd "$logs/${stage}.cmd"
set rc = $status
if ($rc != 0) then
  echo "ERROR: Innovus failed for $stage (exit $rc)"
  exit $rc
endif

if (! -e "${db_dir}/${stage}.db") then
  echo "ERROR: $stage finished but ${db_dir}/${stage}.db was not written"
  exit 1
endif

echo "========== RUN COMPLETE: $stage → ${db_dir}/${stage}.db =========="
exit 0
