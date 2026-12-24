#!/usr/bin/env bash
# test/certificates/questions.sh: a program's laws exported by wap as open questions, answered by wean and then by Lean.
# The true ones, found by tactics or proven in proofs/, must have a record that names both checkers; the false one none, though proofs/
# has a theorem of it from an axiom of the export.
# Exit: 0 all right, 1 otherwise.
set -uo pipefail
TREE=$(cd "$(dirname "$0")/../.." && pwd)
here=$TREE/test/certificates
made=$TREE/data/certificates/questions
records=$made/records.jsonl

rm -rf "$made"
mkdir -p "$made"
cp "$here/sum.wap" "$made/"
PATH=$TREE/data/seed:$PATH wap verify --lean "$made/sum.lean" "$made/sum.wap" >"$made/verify.log" 2>&1
[ -s "$made/sum.lean" ] || { echo "wap exports nothing:"; tail -n 20 "$made/verify.log"; exit 1; }
wanted=$(python3 -I "$here/questions.py" "$made/sum.lean" "$made/Exported.lean" | sort) || exit 1

failed=0
bash "$TREE/scripts/certificates.sh" check "$made/Exported.lean" "$records" "$here"/proofs/*.lean >"$made/check.log" 2>&1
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
