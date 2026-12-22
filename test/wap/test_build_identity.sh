#!/usr/bin/env bash
set -uo pipefail
tree=$(cd "$(dirname "$0")/../.." && pwd -P)
source "$tree/test/native/checks.sh"
source "$tree/scripts/lib/wap-beside.sh"
mkdir -p "$tree/data/build-identity"
scratch=$(mktemp -d "$tree/data/build-identity/run.XXXXXX") || exit 1
first="$scratch/first tree"
second="$scratch/second tree"
helpers=(test/wap/compile.sh test/native/checks.sh scripts/lib/wap-beside.sh scripts/lib/wap-host.sh scripts/lib/platform.sh scripts/lib/slots.sh scripts/job-slot.sh scripts/guarded.sh wap/certificates/sources)
mkdir -p "$first/wap" "$scratch/seed" "$first/lib" "$first/laws" "$first/proofs"
for file in "${helpers[@]}"; do mkdir -p "$first/$(dirname "$file")"; cp "$tree/$file" "$first/$file"; done
printf 'print 1\n' >"$first/wap/one.wap"
printf 'print 2\n' >"$first/wap/two.wap"
cp "$(wap_seed_found)" "$scratch/seed/wap.wasm"
cp -R "$first" "$second"
key() {
	local output
	output=$(wap_compiler_key "$1" "$scratch/seed/wap.wasm") || return 1
	[[ $output =~ ^[0-9a-f]{16}$ ]] || return 1
	printf '%s\n' "$output"
}
baseline=$(key "$first") || exit 1
different_key() { local output; output=$(key "$1") && [ "$output" != "$2" ] && echo changed; }
changed() { check "$1" "$(different_key "$first" "$baseline")" changed; }
refused() {
	local output status
	output=$(wap_compiler_key "$first" "$scratch/seed/wap.wasm" 2>"$scratch/refusal.log"); status=$?
	check "$1" "$([ "$status" != 0 ] && [ -z "$output" ] && [ -s "$scratch/refusal.log" ] && echo refused)" refused
}
check "identical relocated source trees share a key" "$(key "$second")" "$baseline"
mv "$first/wap/one.wap" "$first/wap/renamed.wap"
changed "a source rename changes build identity"
mv "$first/wap/renamed.wap" "$first/wap/one.wap"
printf 'print 1\nprint ' >"$first/wap/one.wap"
printf '2\n' >"$first/wap/two.wap"
changed "file boundaries participate in build identity"
cp "$second/wap/one.wap" "$first/wap/one.wap"
cp "$second/wap/two.wap" "$first/wap/two.wap"
printf '\n' >>"$first/scripts/lib/wap-host.sh"
changed "a sourced build helper changes build identity"
cp "$second/scripts/lib/wap-host.sh" "$first/scripts/lib/wap-host.sh"
printf '\n' >>"$scratch/seed/wap.wasm"
changed "seed bytes participate in build identity"
cp "$(wap_seed_found)" "$scratch/seed/wap.wasm"
cp "$scratch/seed/wap.wasm" "$scratch/seed/types-example.wasm"
changed "seed runtime modules participate in build identity"
mv "$scratch/seed/types-example.wasm" "$scratch/types-example.wasm"
printf 'certificate\n' >"$scratch/seed/own.certs"
printf 'machine code\n' >"$scratch/seed/own.cwasm"
check "seed certificates and machine code do not change source identity" "$(key "$first")" "$baseline"
mv "$first/lib" "$first/lib-held"
refused "a missing source root produces no key"
mv "$first/lib-held" "$first/lib"
mv "$first/scripts/lib/wap-host.sh" "$scratch/wap-host.sh"
refused "a missing build helper produces no key"
mv "$scratch/wap-host.sh" "$first/scripts/lib/wap-host.sh"
mv "$scratch/seed/wap.wasm" "$scratch/seed-held.wasm"
refused "a missing seed produces no key"
mv "$scratch/seed-held.wasm" "$scratch/seed/wap.wasm"
chmod 000 "$first/wap/one.wap"
refused "an unreadable source produces no key"
chmod 644 "$first/wap/one.wap"
cp "$scratch/seed/wap.wasm" "$scratch/seed/types-example.wasm"
chmod 000 "$scratch/seed/types-example.wasm"
refused "an unreadable seed runtime module produces no key"
chmod 644 "$scratch/seed/types-example.wasm"
mv "$scratch/seed/types-example.wasm" "$scratch/types-example.wasm"
mv "$first/wap/one.wap" "$first/wap/a source.wap"
changed "source filenames with spaces participate in build identity"
mv "$first/wap/a source.wap" "$first/wap/one.wap"
ln -s one.wap "$first/wap/alias.wap"
changed "a source file symlink participates by its logical name"
mv "$first/wap/alias.wap" "$scratch/alias.wap"
mkdir "$scratch/external"
cp "$first/wap/one.wap" "$scratch/external/dependency.wap"
ln -s "$scratch/external" "$first/wap/linked"
linked=$(key "$first") || exit 1
printf '\n' >>"$scratch/external/dependency.wap"
check "a source directory symlink includes its file contents" "$(different_key "$first" "$linked")" changed
third="$scratch/third tree"
fourth="$scratch/fourth tree"
cp -R "$second" "$third"
cp -R "$second" "$fourth"
mkdir "$third/wap/z-target"
ln -s z-target "$third/wap/a-alias"
ln -s z-target "$fourth/wap/a-alias"
mkdir "$fourth/wap/z-target"
for copy in "$third" "$fourth"; do cp "$second/wap/one.wap" "$copy/wap/z-target/dependency.wap"; done
expected=$(key "$fourth") || exit 1
check "directory aliases have creation-order-independent identity" "$(key "$third")" "$expected"
before_alias=$(key "$third") || exit 1
ln -s z-target "$third/wap/zz-alias"
check "each directory alias contributes its logical path" "$(different_key "$third" "$before_alias")" changed
chmod 000 "$first/lib"
refused "an unreadable source directory produces no key"
chmod 755 "$first/lib"
exit "$failures"
