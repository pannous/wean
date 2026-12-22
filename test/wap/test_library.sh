#!/usr/bin/env bash
# every library module compiles alone and the proof vocabulary verifies, as the seed refresh checks them
# (scripts/lib/wap-beside.sh wap_library_compiled, wap_library_verified), by the compiler under test in this test's own
# folder, beside the tree's library
source "$(dirname "$0")/compile.sh"
wap_beside_copied "$tree" "$stage" && wap_seed_linked "$compiler" "$stage" >/dev/null || exit 1
wap_library_compiled "$stage/wap.wasm"
wap_library_verified "$(tools_built)" "$tree"
