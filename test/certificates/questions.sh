#!/usr/bin/env bash
# test/certificates/questions.sh: a program's laws exported by wap as open questions, answered by wean and then by Lean.
# The true ones must have a record that names both checkers, the false one none.
# Exit: 0 all right, 1 otherwise.
set -uo pipefail
TREE=$(cd "$(dirname "$0")/../.." && pwd)
here=$TREE/test/certificates
source=$TREE/probes/certificates
made=$TREE/data/certificates/questions
wean=$TREE/data/lean/wean/bin/lean
shipped=$HOME/.elan/toolchains/leanprover--lean4---v$(sed 's/.*:v//' "$TREE/wean/lean-toolchain")/bin/lean
records=$made/records.jsonl

prepare() { # <who> <its lean>: the export and the bridge compiled in a folder of its own
  mkdir -p "$made/$1" && cp "$made/Exported.lean" "$made/$1/" && cd "$made/$1" || return 1
  LEAN_PATH=$PWD "$2" -o Exported.olean Exported.lean >compiled.log 2>&1 &&
    LEAN_PATH=$PWD "$2" -R "$source" -o Bridge.olean "$source/Bridge.lean" >>compiled.log 2>&1 ||
    { echo "the export is not compiled by $1:"; tail -n 20 compiled.log; return 1; }
}
answer() { # <who> <its lean> <the file with its kernel>: 0 with all answered, 1 with some open
  local modules=$source/.lake/build/lib/lean
  LEAN_PATH=$made/$1:$modules "$2" --run "$source/Certify.lean" "$made/$1/Exported.lean" "$1" "$records" \
    "$3" "$source/Certify.lean" "$modules"/Certificates/{Sha256,Fingerprint,Axioms,Record}.olean >"$made/$1.log" 2>&1
}

(cd "$source" && "$(dirname "$wean")/lake" build Certificates) >"$TREE/data/certificates/build.log" 2>&1 || { tail -n 20 "$TREE/data/certificates/build.log"; exit 1; }
rm -rf "$made"
mkdir -p "$made"
cp "$here/sum.wap" "$made/"
PATH=$TREE/data/seed:$PATH wap verify --lean "$made/sum.lean" "$made/sum.wap" >"$made/verify.log" 2>&1
[ -s "$made/sum.lean" ] || { echo "wap exports nothing:"; tail -n 20 "$made/verify.log"; exit 1; }
wanted=$(python3 -I "$here/questions.py" "$made/sum.lean" "$made/Exported.lean" | sort) || exit 1
prepare lean "$shipped" &
prepare wean "$wean" || exit 1
wait $! || exit 1

failed=0
for who in wean lean; do
  if [ "$who" = wean ]; then answer wean "$wean" "$(dirname "$wean")/wean.cwasm"; else answer lean "$shipped" "$(ls "$(dirname "$shipped")"/../lib/lean/libleanshared.{dylib,so} 2>/dev/null)"; fi
  [ $? = 1 ] || { echo "$who does not say that one is open:"; tail -n 5 "$made/$who.log"; failed=1; }
done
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
