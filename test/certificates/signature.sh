#!/usr/bin/env bash
# test/certificates/signature.sh: the signed records that wap reads hold as they are, and not with one byte changed or with another's signature.
# It needs no private key. Exit: 0 all right, 1 otherwise.
set -uo pipefail
tree=$(cd "$(dirname "$0")/../.." && pwd)
records=$tree/probes/certificates/records.jsonl
made=$tree/data/certificates/signature
certificates() { bash "$tree/scripts/certificates.sh" "$@" 2>/dev/null; }
failed=0
wrong() { echo "✗ $1"; failed=1; }
rm -rf "$made"; mkdir -p "$made"
certificates verify "$records" >/dev/null || wrong "the records are not signed by wean"
sed 's/"axioms":\[[^]]*\]/"axioms":[]/' "$records" >"$made/changed"; cp "$records.sig" "$made/changed.sig"
! certificates verify "$made/changed" || wrong "records without their axioms are taken"
ssh-keygen -q -t ed25519 -N '' -f "$made/other"
cp "$records" "$made/theirs"; ssh-keygen -Y sign -q -f "$made/other" -n wean-certificate <"$records" >"$made/theirs.sig"
! certificates verify "$made/theirs" || wrong "another's signature is taken"
# the benevolent signature counts only where it is asked for, and never for wean's (notes/benevolent-trust.md)
cp "$records" "$made/shared"; cp "$records.benevolent.sig" "$made/shared.benevolent.sig"
certificates verify --benevolent "$made/shared" | grep -q "signed by benevolent" || wrong "a benevolent signature is not taken where it is asked for"
! certificates verify "$made/shared" >/dev/null || wrong "a benevolent signature counts without being asked for"
cp "$records.benevolent.sig" "$made/shared.sig"
! certificates verify "$made/shared" >/dev/null || wrong "a benevolent signature passes for wean's"
cp "$records.benevolent.sig" "$made/changed.benevolent.sig"
! certificates verify --benevolent "$made/changed" >/dev/null || wrong "a benevolent signature holds for changed records"
[ $failed != 0 ] || echo "signed by wean, a change and another's key refused"
exit $failed
