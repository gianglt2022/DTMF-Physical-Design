# setup.tcl

global var

set var(reports) OUTPUTS/reports
set var(logs) OUTPUTS/logs
set var(dbs) dbs

set var(design_top) DTMF_CHIP

# Baseline speed
set var(vclk1_period) 5.5
set var(max_fanout) 50
set var(design_flow_effort) standard
set var(false_path_data_io) 0

# Baseline floorplan
set var(core_width) 840

set var(pdk_root) pdks/tsmc18_1p6m

set var(lef_files) [list \
  [file join $var(pdk_root) pnr_tech_files tech.lef] \
  [file join $var(pdk_root) abstracts stdcells.lef] \
  [file join $var(pdk_root) abstracts pads.lef] \
  [file join $var(pdk_root) abstracts macros.lef] \
]

set var(netlist)   INPUTS/netlist/dtmf_chip.v
set var(mmmc_file) INPUTS/constraints/dtmf.mmmc

set var(power_net) VDD
set var(gnd_net)   VSS

# --- baseline floorplan (µm) ---
set var(io_file)      INPUTS/fp/dtmf.io

set var(fp_site)      tsm3site
set var(io_fillers) {PFEED50 PFEED35 PFEED20 PFEED10 PFEED5 PFEED2 PFEED1 PFEED01}
set var(io_filler_prefix) IOFILL

set var(scan_def) INPUTS/def/scan_input.def

# Signal routing layers.
set var(route_bottom_layer) 1
set var(route_top_layer)    6

# --- CTS ---
set var(cts_buf) {
  CLKBUFX1 CLKBUFX12 CLKBUFX16 CLKBUFX2 CLKBUFX20
  CLKBUFX3 CLKBUFX4 CLKBUFX8 CLKBUFXL
}
set var(cts_inv) {
  CLKINVX1 CLKINVX12 CLKINVX16 CLKINVX2 CLKINVX20
  CLKINVX3 CLKINVX4 CLKINVX8 CLKINVXL
}
set var(cts_logic) {
  AND2X1 AND2X2 AND2X4 AND2XL
  MX2X1 MX2X2 MX2X4 MX2XL
  MXI2X1 MXI2X2 MXI2X4 MXI2XL
}
set var(cts_max_transition_trunk) 150ps
set var(cts_max_transition_leaf) 100ps
set var(cts_spec) "OUTPUTS/reports/cts/ccopt.spec"
set var(cts_useful_skew) "true"
set var(cts_useful_skew_post_route) "true"
set var(cts_target_skew) 0

set var(dont_use_cells) "*XL"
set var(input_activity) 0.2
set var(sequential_activity) 0.1

# Make and the runner also read these settings with plain Tcl.
if {[llength [info commands set_default_switching_activity]]} {
    set_default_switching_activity -input_activity $var(input_activity) -sequential_activity $var(sequential_activity)
}

set var(filler_cells) [list FILL1 FILL2 FILL4 FILL8 FILL16 FILL32 FILL64]

