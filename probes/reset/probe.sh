#!/usr/bin/env bash
# Check that a saved consumer sees a module's callback container replaced with its defaults, then installed again.
# Run from any checkout: bash probes/reset/probe.sh. Generated programs and build output stay under data/.
probe_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)
source "$probe_root/test/wap/compile.sh"
cp "$probe_root/probes/reset/"*.wap "$stage/"
check "a saved consumer reads replacement callback state across modules" "$(ran reset_lifecycle "$(cat "$probe_root/probes/reset/lifecycle.wap")")" '7
3
12'
exit $((failures > 0))
