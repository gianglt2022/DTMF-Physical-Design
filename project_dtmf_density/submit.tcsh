#!/bin/tcsh
# submit.tcsh — copy full project tree to the class inbox under /tresemi
#
# Usage (from project root):
#   ./submit.tcsh
#
# Preferred DB path: dbs/finish.db at this project root.
# If missing but a nested */dbs/finish.db exists, promote a copy to dbs/finish.db.
#
# Inbox: /tresemi/data/submissions/project_dtmf/inbox/$USER/
# Re-run until the instructor closes the inbox.

set kit = `dirname $0`
cd $kit
set kit = `pwd`

set inbox_root = /tresemi/data/submissions/project_dtmf/inbox
set dest = $inbox_root/$USER

# --- resolve finish.db ---
set finish = dbs/finish.db
if (-e "$finish" || -d "$finish") then
  echo "INFO: OK $finish"
else
  set found = ""
  set found = `find . -path '*/dbs/finish.db' -print | head -1`
  if ("$found" == "") then
    echo "ERROR: no dbs/finish.db (and no nested */dbs/finish.db)."
    echo "ERROR: write finish.db under project-root dbs/ then re-run ./submit.tcsh"
    exit 1
  endif
  echo "WARN: project-root dbs/finish.db missing — promoting $found -> dbs/finish.db"
  mkdir -p dbs
  rm -rf dbs/finish.db
  cp -a "$found" dbs/finish.db
  echo "INFO: promoted OK"
endif

# --- soft WARNs ---
if (! -f SCRIPTS/setup.tcl) then
  echo "WARN: missing SCRIPTS/setup.tcl (still submitting)"
endif
if (! -d SCRIPTS) then
  echo "WARN: missing SCRIPTS/ (still submitting)"
endif
if (! -d INPUTS) then
  echo "WARN: missing INPUTS/ (still submitting)"
endif

if (! -d $inbox_root) then
  echo "ERROR: inbox root missing: $inbox_root — contact instructor"
  exit 1
endif

# Detect closed inbox (not writable)
(touch $inbox_root/.submit_write_test)
if ($status != 0) then
  echo "ERROR: inbox not writable (closed after deadline?) — $inbox_root"
  exit 1
endif
rm -f $inbox_root/.submit_write_test

mkdir -p $dest
if ($status != 0) then
  echo "ERROR: cannot create $dest (closed or ACL?) — contact instructor"
  exit 1
endif

echo "INFO: copy -> $dest"
# Prefer rsync when available; else cp -a (Cadence PATH sometimes hides system rsync)
set have_rsync = 0
if (-x /usr/bin/rsync) then
  set have_rsync = 1
  set rsync_bin = /usr/bin/rsync
else
  which rsync > /dev/null
  if ($status == 0) then
    set have_rsync = 1
    set rsync_bin = `which rsync`
  endif
endif

if ($have_rsync) then
  $rsync_bin -a --delete \
    --exclude 'runs/pnr_run_[0-9]*' \
    --exclude 'innovus_temp_*' \
    --exclude '.submit_write_test' \
    ./ $dest/
  set rc = $status
else
  rm -rf $dest
  mkdir -p $dest
  cp -a ./ $dest/
  set rc = $status
endif
if ($rc != 0) then
  echo "ERROR: copy failed (exit $rc)"
  exit $rc
endif

if (! -e $dest/dbs/finish.db && ! -d $dest/dbs/finish.db) then
  echo "ERROR: after copy, $dest/dbs/finish.db still missing"
  exit 1
endif

echo "INFO: submit OK — $dest"
echo "INFO: confirmed $dest/dbs/finish.db"
exit 0
