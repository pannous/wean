#!/usr/bin/env bash
# wap verify's proof certificates (wap/prove/certificates.wap): a proof certified once is taken in a later
# run without its search, and the verdicts stay the ones a search gives.
# Run it with bash test/wap/test_certificates.sh; its modules run on the native wap on PATH
source "$(dirname "$0")/compile.sh"
wap=$(tools_built) || exit 1
seed=$(dirname "$wap")/wap-seed
folder="$data/certificates.$$"
mkdir -p "$folder"
cat >"$folder/let_result.wap" <<'EOF'
g(n: nat): nat := n * 2
p(n: nat): nat := {
	m = n + 1
	m * g(m)
}
law r: p(2) == 18 := refl
EOF
verified() { "$wap" "$seed/verify.wasm" --seed "$seed" "$@" "$folder/let_result.wap" 2>&1 | head -1; }
check "wap verify proves a law" "$(verified)" "r: Proved"
# wap verify uses the certificates beside the program and writes the ones of the proofs it found there (wiki/cli.md)
own="$folder/let_result.certs"
proved() { "$wap" verify "$@" "$folder/let_result.wap" 2>/dev/null | head -1; }
check "wap verify writes the certificates of the proofs it found beside the program" "$(proved) $(test -s "$own" && echo written)" "r: Proved written"
check "a law proved with the certificates of an earlier run is proved" "$(proved)" "r: Proved"
check "wap verify --again trusts no certificate and writes them afresh" "$(printf 'no certificates' >"$own"; echo $("$wap" verify --again "$folder/let_result.wap" 2>&1 | grep -c 'let_result.certs holds') $(proved) $("$wap" verify "$folder/let_result.wap" 2>&1 | grep -c 'let_result.certs holds'))" "0 r: Proved 0"
# a wap without its certificate file, or with one wap's key did not sign, says so in a line and proves by searching
cloned "$(dirname "$wap")" "$folder/bin" && rm -f "$folder/bin/wap-seed/types/types.certs"*
cloned_verified() { "$folder/bin/wap" verify "$folder/let_result.wap"; }
check "a missing certificate file is said in a line, the law proved by searching" "$(cloned_verified 2>&1 >/dev/null | grep -c 'types.certs is missing') $(cloned_verified 2>/dev/null | head -1)" "1 r: Proved"
cp "$own" "$folder/bin/wap-seed/types/types.certs"
check "a certificate file wap's key did not sign is refused by name" "$(cloned_verified 2>&1 >/dev/null | grep -o 'types.certs is not signed by the key')" "types.certs is not signed by the key"
check "the types module's certificates leave every verdict as it is without them" "$("$wap" verify "$folder/let_result.wap" 2>/dev/null)" "$(cloned_verified 2>/dev/null)"
# a law its search leaves open stays open with the certificates of that search: a certificate never upgrades a verdict
cat >"$folder/open_law.wap" <<'EOF'
law added_alike(a: i64, b: i64): a + b == b + a
law turned(a: int, b: int): a + b == b + a
law used(a: int, b: int): b + a == a + b := by turned
axioms of added_alike
axioms of used
EOF
verdicts() { "$wap" verify "$@" "$folder/open_law.wap" 2>/dev/null; }
cold=$(verdicts --again)
check "certified runs say what runs without certificates say, the axioms too" "$(verdicts)" "$cold"
# --all checks the laws of the modules the program uses too, each module's certificates beside it
cat >"$folder/helper.wap" <<'EOF'
law swapped(a: int, b: int): a * b == b * a
twice(n: int) as int := n * 2
EOF
printf 'use "helper.wap"\nlaw own(n: int): twice(n) == n + n\n' >"$folder/app.wap"
check "wap verify --all checks the laws of the modules the program uses" "$("$wap" verify --all "$folder/app.wap" 2>/dev/null | grep '^helper.swapped:') $(test -s "$folder/helper.certs" && echo written)" "helper.swapped: Proved written"
# a plain build reads and writes no certificates; wap build --certificates proves what it builds and writes them
mkdir -p "$folder/plain" "$folder/proving"
cp "$folder/let_result.wap" "$folder/plain/"; cp "$folder/let_result.wap" "$folder/proving/"
(cd "$folder/plain" && "$wap" build --wasm let_result.wap >/dev/null 2>&1)
(cd "$folder/proving" && "$wap" build --wasm --certificates let_result.wap >/dev/null 2>&1)
check "only wap build --certificates writes certificates" "$(ls "$folder/plain" "$folder/proving" | grep -c '\.certs$') $(test -s "$folder/proving/let_result.certs" && echo proving)" "1 proving"
check "every law program has the verdicts of a search whether it reads the certificates its own first run wrote" "$(bash "$(dirname "$0")/../../scripts/certify.sh" --check --wap "$wap" >/dev/null 2>&1; echo $?)" "0"
# the declarations kept beside the types module's certificates are signed with them: kept ones the key did not sign
# turn the whole set off, said in a line, and the law is proved by searching
kept="$folder/bin/wap-seed/types/types.certs.declarations"
rm -f "$folder/bin/wap-seed/types/types.certs"* && cp "$seed/types/types.certs" "$seed/types/types.certs.sig" "$folder/bin/wap-seed/types/" && printf 'not kept by wap' >"$kept"
check "kept declarations the key did not sign turn their certificates off in a line, the law proved by searching" "$(cloned_verified 2>&1 >/dev/null | grep -c 'not signed by the key') $(cloned_verified 2>/dev/null | head -1)" "1 r: Proved"
# a run that brings verify's warm state in (verify.warm beside the seed, written by the run before) says what the run
# that wrote it said, a refusal's types as written too
cloned "$(dirname "$wap")" "$folder/warm" && rm -f "$folder/warm/wap-seed/verify.warm"
printf 'g(n: nat): nat := n * 2\nlaw doubled(n: nat): g(n) == n + n := by auto\n' >"$folder/refused.wap"
warm_verified() { "$folder/warm/wap" verify --again "$folder/refused.wap" 2>/dev/null; }
check "a run with verify's warm state says what the run without it said" "$(cold=$(warm_verified); test -s "$folder/warm/wap-seed/verify.warm" && test "$(warm_verified)" = "$cold" && echo same)" "same"
# a run of a program with laws says it is not certified, each run, and runs on; once wap verify certifies it, nothing (wiki/proof.md)
printf 'law two: 1 + 1 == 2\nprint 3\n' >"$folder/certified.wap"
certified_ran() { "$wap" --no-window --mute "$folder/certified.wap" 2>&1; }
check "a program with laws is not certified until wap verify certifies it" "$(certified_ran | grep -c 'certified.wap is not certified: wap verify') $(certified_ran | grep -c 'is not certified') $(certified_ran | tail -1) $("$wap" verify "$folder/certified.wap" >/dev/null 2>&1; certified_ran)" "1 1 3 3"
# wap verify --stage-costs says what each stage of its compile cost, as a compile's --stage-costs does, or that the host
# has no instructions clock to count them
check "wap verify --stage-costs says each stage's cost" "$("$wap" "$seed/verify.wasm" --seed "$seed" --stage-costs "$folder/let_result.wap" 2>&1 >/dev/null | grep -cE '^type and typed rules: [0-9]|^stage costs: unavailable')" "1"
# wap verify without a program, or with an option it has not, says how it is called and exits 2 (wiki/cli.md)
refused_verify() { "$wap" verify "$@" 2>&1 >/dev/null | grep -c '^wap: .*it is wap verify '; echo "exit ${PIPESTATUS[0]}"; }
check "wap verify without a program says how it is called" "$(refused_verify)" "1
exit 2"
check "wap verify refuses an option it has not" "$(refused_verify --nope "$folder/let_result.wap")" "1
exit 2"
# a certificate names its kernel by the kernel's sources, so another build of the same kernel takes it: here a verify
# whose warm state was written while the kernel had one more comment line
other="$folder/other"
cloned "$tree/wap" "$other" && echo "# a comment" >>"$other/kernel/forms.wap" && cp "$compiler" "$other/wap.wasm"
"$wap" "$other/wap.wasm" --sources warm "$other/warm.packed" >/dev/null 2>&1 && "$wap" "$compiler" "$other/prove/verify.wap" "$folder/other.wasm" >/dev/null 2>&1
signed() {
	local said
	said=$("$wap" "$1" --seed "$seed" --certificates --certify "$folder/built.certs" "$folder/let_result.wap" 2>&1)
	echo "$(head -1 <<<"$said") $(grep -c '[1-9][0-9]* kernel changed' <<<"$said")"
}
check "a certificate one build signed is taken by another build of the same kernel" "$(signed "$seed/verify.wasm"), $(signed "$folder/other.wasm")" "r: Proved 0, r: Proved 0"
# a class's own text replaces the one its class is given, so what calls it, the class's show, keeps its certificate
printf 'class person {name: text}\ntext(p: person) := "P " + p.name\n' >"$folder/own_text.wap"
own_text_changed() { "$wap" "$seed/verify.wasm" --seed "$seed" --certificates --certify "$folder/own_text.certs" "$folder/own_text.wap" 2>&1 | grep -c '[1-9][0-9]* type changed'; }
check "a class's own text keeps the certificates of what calls it" "$(own_text_changed; own_text_changed; own_text_changed)" "0
0
0"
rm -rf "$folder"
exit $((failures > 0))
