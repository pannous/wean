#!/usr/bin/env bash
# A call whose argument must meet a subtype's condition runs without that test when a law the used module proved has
# the condition as its conclusion (wiki/subtype.md): `wap build --wasm` carries each law it proved as a theorem, and an
# app built with --certificates proves its conditions by them (wiki/cli.md).
source "$(dirname "$0")/compile.sh"
wap=$(tools_built) || exit 1

# the library with its law, a program of its own for certify.sh --check; the plain library is the same without the law
library_with_law="$(dirname "$0")/subtype_laws_lib.wap"
program='use "lib.wasm"
f(k: int) as int := positive(bump(k))
print f(7)'

mkdir -p "$stage/plain" "$stage/proved"
grep -v '^law ' "$library_with_law" >"$stage/plain/lib.wap"
cp "$library_with_law" "$stage/proved/lib.wap"
for kind in plain proved; do
	(cd "$stage/$kind" && "$wap" build --wasm --certificates lib.wap >/dev/null 2>&1) || { echo "the $kind library did not build"; exit 1; }
	printf '%s\n' "$program" >"$stage/$kind/app.wap"
	# the proving build's module of the program, app.mod.wasm, and the program compiled to run, app.ran.wasm
	(cd "$stage/$kind" && "$wap" build --wasm --certificates app.wap >/dev/null 2>&1)
	$wap "$compiler" "$stage/$kind/app.wap" "$stage/$kind/app.ran.wasm" >/dev/null 2>&1
done
check "a call proved by the module's law runs" "$($wap "$stage/proved/app.ran.wasm" 2>&1)" "50"
check "a call without a proved law runs" "$($wap "$stage/plain/app.ran.wasm" 2>&1)" "50"
check "the proved call carries no test" "$([ "$(wc -c <"$stage/proved/app.mod.wasm")" -lt "$(wc -c <"$stage/plain/app.mod.wasm")" ] && echo smaller)" "smaller"
exit $((failures > 0))
