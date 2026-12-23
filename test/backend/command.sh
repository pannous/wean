#!/usr/bin/env bash
# test/backend/command.sh: what wean's lean answers to wrong switches and files, against what Lean's own answers.
# A line for each command line that is not alike, with the difference. Exit: 0 all alike, 1 otherwise.
set -uo pipefail
TREE=$(cd "$(dirname "$0")/../.." && pwd)
bin=$TREE/data/lean/wean/bin
shipped=$HOME/.elan/toolchains/leanprover--lean4---v$(sed 's/.*:v//' "$(dirname "$0")/../../wean/lean-toolchain")/bin
COMMANDS=(-z --foo --version=3 --threads -j -vz --s --load-dynlib nofile.lean -c --stats=2 -o "a.lean b.lean")
# help names these only where there is more than one thread
OF_THREADS='^ +(-j, --threads|-s, --tstack|--server|--worker)'

# without what is the platform's: the target, the folder of the command, the quotes and hints of its getopt_long
answer() {
  "$@" </dev/null 2>&1 | sed -E "s/^(Lean \(version [^,]*), [^,]*/\1/; s|^/[^ ]*/lean: |lean: |; s/[\`']//g; s/; possibilities:.*//" |
    grep -vE "$OF_THREADS"
  echo "exit ${PIPESTATUS[0]}"
}

failed=0
for arguments in "${COMMANDS[@]}"; do
  read -ra words <<<"$arguments"
  difference=$(diff <(answer "$shipped/lean" "${words[@]}") <(answer "$bin/lean" "${words[@]}")) && continue
  printf 'differs: lean %s\n%s\n' "$arguments" "$difference"
  failed=1
done
[ $failed = 0 ] && echo "${#COMMANDS[@]} alike"
exit $failed
