# project_dtmf — Makefile stage stepper (GNU make)
#
# Usage:
#   make help
#   make import
#   make floorplan
#   make place
#   make cts
#   make route
#   make routeopt
#   make finish
#   make all
#   make view STAGE=place
#   make clean-dbs
#   make clean-logs
#
# Source files are order-only prerequisites so edits do not invalidate saved checkpoints.
# Edit SCRIPTS/setup.tcl in your run copy. Rebuild from import after changing clock settings.
# Requires: innovus on PATH (Cadence env), /bin/make

# Read plain-literal settings from setup.tcl with sed (no tclsh needed).
DB_DIR  := $(shell sed -n 's/^set var(dbs)[[:space:]]*//p' SCRIPTS/setup.tcl)
LOG_DIR := $(shell sed -n 's/^set var(logs)[[:space:]]*//p' SCRIPTS/setup.tcl)
ifeq ($(strip $(DB_DIR)),)
$(error Could not read the database directory from SCRIPTS/setup.tcl)
endif
ifeq ($(strip $(LOG_DIR)),)
$(error Could not read the log directory from SCRIPTS/setup.tcl)
endif
export DB_DIR LOG_DIR

# Innovus never overwrites a log: a re-run leaves <stage>.log and writes <stage>.log1, .log2 ...
# Remove the stage's old log, verbose log and command files first, so the new run is always <stage>.log.
define run_stage
	rm -f -- "$(LOG_DIR)/$(1)".log "$(LOG_DIR)/$(1)".log[0-9]* "$(LOG_DIR)/$(1)".logv "$(LOG_DIR)/$(1)".logv[0-9]* "$(LOG_DIR)/$(1)".cmd "$(LOG_DIR)/$(1)".cmd[0-9]*
	./run_stage.tcsh $(1)
endef

STAGES := import floorplan place cts route routeopt finish

.PHONY: all help clean-dbs clean-logs view $(STAGES)

all: $(DB_DIR)/finish.db

help:
	@echo "Targets: $(STAGES) all view clean-dbs clean-logs"
	@echo "  make <stage>     build the stage from saved prerequisite DBs"
	@echo "  make all         import → finish"
	@echo "  make view STAGE=place"
	@echo "  make clean-dbs   remove $(DB_DIR)/*.db (keeps INPUTS/SCRIPTS)"
	@echo "  make clean-logs  remove every log, .logv and .cmd in $(LOG_DIR)"

import: $(DB_DIR)/import.db
floorplan: $(DB_DIR)/floorplan.db
place: $(DB_DIR)/place.db
cts: $(DB_DIR)/cts.db
route: $(DB_DIR)/route.db
routeopt: $(DB_DIR)/routeopt.db
finish: $(DB_DIR)/finish.db

$(DB_DIR)/import.db: | SCRIPTS/import.tcl SCRIPTS/setup.tcl INPUTS/constraints/dtmf.sdc INPUTS/netlist/dtmf_chip.v INPUTS/constraints/dtmf.mmmc
	$(call run_stage,import)

$(DB_DIR)/floorplan.db: $(DB_DIR)/import.db | SCRIPTS/floorplan.tcl SCRIPTS/setup.tcl INPUTS/fp/dtmf.io
	$(call run_stage,floorplan)

$(DB_DIR)/place.db: $(DB_DIR)/floorplan.db | SCRIPTS/place.tcl INPUTS/def/scan_input.def
	$(call run_stage,place)

$(DB_DIR)/cts.db: $(DB_DIR)/place.db | SCRIPTS/cts.tcl SCRIPTS/setup.tcl
	$(call run_stage,cts)

$(DB_DIR)/route.db: $(DB_DIR)/cts.db | SCRIPTS/route.tcl SCRIPTS/setup.tcl
	$(call run_stage,route)

$(DB_DIR)/routeopt.db: $(DB_DIR)/route.db | SCRIPTS/routeopt.tcl
	$(call run_stage,routeopt)

$(DB_DIR)/finish.db: $(DB_DIR)/routeopt.db | SCRIPTS/finish.tcl
	$(call run_stage,finish)

view:
	@if [ -z "$(STAGE)" ]; then echo "Usage: make view STAGE=place"; exit 1; fi
	@if [ ! -e "$(DB_DIR)/$(STAGE).db" ]; then echo "ERROR: missing $(DB_DIR)/$(STAGE).db"; exit 1; fi
	innovus -64 -stylus -db "$(DB_DIR)/$(STAGE).db"

clean-dbs:
	rm -rf -- "$(DB_DIR)"/*.db
	@mkdir -p "$(DB_DIR)"

clean-logs:
	rm -f -- "$(LOG_DIR)"/*.log "$(LOG_DIR)"/*.log[0-9]* "$(LOG_DIR)"/*.logv "$(LOG_DIR)"/*.logv[0-9]* "$(LOG_DIR)"/*.cmd "$(LOG_DIR)"/*.cmd[0-9]*
