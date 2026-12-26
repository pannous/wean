# test/backend/programs.sh, for the tests that ask programs of wean and Lean's own (source it before the arguments are read):
#   . "$(dirname "$0")/programs.sh"
# It takes `--narrow`, if that is the first argument: then the programs of wean are those whose addresses have 32 bits (notes/address-width.md).
# The programs and wean of each width have their place (scripts/wasm.sh), and what a test makes with them goes there too.
TREE=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
NARROW=()
[ "${1:-}" != --narrow ] || { NARROW=(--narrow); shift; }
place=$TREE/data/lean${NARROW:+/narrow}
bin=$place/wean/bin
shipped=$HOME/.elan/toolchains/leanprover--lean4---v$(sed 's/.*:v//' "$TREE/wean/lean-toolchain")/bin
