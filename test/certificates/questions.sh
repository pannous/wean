#!/usr/bin/env bash
# test/certificates/questions.sh [<wax>]: a program's laws exported by that program, else by the seed's wap, as open questions, answered by wean and then by Lean.
# The true ones, found by tactics or proven in proofs/, must have a record that names both checkers; the false one none, though proofs/
# has a theorem of it from an axiom of the export.
# Exit: 0 all right, 1 otherwise.
set -uo pipefail
TREE=$(cd "$(dirname "$0")/../.." && pwd)
here=$TREE/test/certificates
made=$TREE/data/certificates/questions
records=$made/records.jsonl
exporter=${1:-$TREE/data/seed/wap}

rm -rf "$made"
mkdir -p "$made"
program=$made/sum.$(basename "$exporter")
cp "$here/sum.wap" "$program"
# --again: a law that the exporter has a certificate for would stand in the export as an axiom
PATH=$(dirname "$exporter"):$PATH "$exporter" verify --again --lean "$made/sum.lean" "$program" >"$made/verify.log" 2>&1
[ -s "$made/sum.lean" ] || { echo "$exporter exports nothing:"; tail -n 20 "$made/verify.log"; exit 1; }
wanted=$(python3 -I "$here/questions.py" "$made/sum.lean" "$made/Exported.lean" | sort) || exit 1
# what the program declares stands in a namespace, whose name is the exporter's
namespace=$(sed -n 's/^namespace //p' "$made/sum.lean")
mkdir "$made/proofs"
for proof in "$here"/proofs/*.lean; do sed "s/Wap\./$namespace./g" "$proof" >"$made/proofs/${proof##*/}"; done

failed=0
bash "$TREE/scripts/certificates.sh" check "$made/Exported.lean" "$records" "$made"/proofs/*.lean >"$made/check.log" 2>&1
[ $? = 1 ] || { echo "that one is open is not said:"; tail -n 20 "$made/check.log"; failed=1; }
given=$(python3 -I - "$records" <<'PYTHON'
import json, sys
for line in open(sys.argv[1]):
    record = json.loads(line)
    print(record["question"], "proved", *[checker["name"] for checker in record["checkers"]])
PYTHON
)
difference=$(diff <(echo "$wanted" | sed -n 's/ proved$/ proved wean lean/p') <(echo "$given" | sort)) ||
  { printf 'the records differ from what is true:\n%s\n' "$difference"; failed=1; }
[ $failed = 0 ] && echo "$(echo "$wanted" | grep -c proved) questions answered by both, the false one by neither"
exit $failed
