#!/usr/bin/env bash
# Called by a relative path, as the cloud calls scripts/refresh-seed.sh: job-slot.sh takes this run for wean's, not wap's.
# With a folder as argument it runs there instead, as a run of wap's would, and is taken for wap's.
slots=$(cd "$(dirname "$0")/../../scripts" && pwd)
cd "${1:-.}" || exit 2
source "$slots/lib/platform.sh"
source <(sed -n '/^WAP_HEAVY_RUNS=/p; /^folder_of()/p; /^wap_heavy_run()/,/^}/p' "$slots/job-slot.sh")
# the runs of others on this machine are left out: only this one is judged
ps() { command ps "$@" | grep -E 'probes/slots/refresh-seed\.sh'; }
if wap_heavy_run; then echo "wap's"; else echo "wean's"; fi
