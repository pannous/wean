#!/bin/bash
# certify.sh [--install] [<program.wap|folder>…]: the types module's certificates written and signed
# (wap/prove/certificates.wap) into the tree's built wap's seed folder, with --install also into the installed
# seed's, which publishes them (scripts/refresh-seed.sh); then each library module's own, lib/<module>.certs (laws/ and proofs/ alike), signed
# together by lib/library.certs.sig. Each program is verified once by the tree's verify tool, given the certificates so
# far and adding one for each question its provers answer, so a question the types module asks of any of the programs
# is proved once; each library module is verified after the ones it uses, given theirs, so its file holds only the
# questions it asks itself. The files are signed with the Mac's certificate key, which never leaves it, and wap verify
# reads them only where the signature holds against wap/certificates/allowed_signers. The programs are the wiki pages'
# tests by default.
# certify.sh --library: the library modules' only, given the tree's built wap's types certificates.
# certify.sh --check [<program.wap|folder>…]: no key needed, nothing installed. Each program with a law, a theorem or an
# axiom, and each such program a test/wap script writes (--wap <native wap> uses the tools beside that wap and takes no slot), is verified twice by the tree's verify tool: trusting
# no certificate and writing its own afresh (cold, --again), and with the types module's and the ones the cold run wrote
# (warm). The verdict of every law must be the same cold and warm, as a proof read back is the proof a search finds; a
# line that differs is printed with its program and the exit is 1.
set -eo pipefail
KEY=~/.ssh/wap_certificates
SIGNER=wap
NAMESPACE=wap-certificate
tree=$(cd "$(dirname "$0")/.." && pwd)
source "$tree/scripts/lib/wap-beside.sh"
# the ending of the declarations a certificates file keeps beside it, signed with it
KEPT_ENDING=${WAP_CERTIFIED[2]#"${WAP_CERTIFIED[0]}"}
installed=$(dirname "$(wap_seed_found)")
signers=$tree/wap/certificates/allowed_signers
DEFAULT_PROGRAMS=("$tree"/test/test_*_page.wap)
# a program whose verify runs past this cap gets no certificates here: its slow verify is a cloud probe, never the landing's
VERIFY_SECONDS=120
# the certified folders where the tree holds them (scripts/lib/wap-beside.sh WAP_CERTIFIED_FOLDERS)
sources=($(for folder in "${WAP_CERTIFIED_FOLDERS[@]}"; do at=$(wap_part_at "$tree" "$folder"); [[ -d $at ]] && echo "$at"; done))
# the programs a script writes between <<'EOF' and EOF, one file each in <folder>, where a line states a law
heredoc_programs() {
	local script=$1 folder=$2
	awk -v dir="$folder" -v base="$(basename "$script" .sh)" '/<<.?EOF.?$/ {n++; out=sprintf("%s/%s-%d.wap", dir, base, n); next} /^EOF$/ {out=""; next} out {print > out}' "$script"
}
# the verdict lines of a verify run: the verdict's word, never what it rests on, nor the count of certificates it used
verdicts() { { grep -E '^[A-Za-z_0-9.]+: ' | grep -v '^certificates: ' || true; } | sed -E 's/, rests on.*//'; }

check= library_only= install= given_wap=
while [[ ${1-} == -* ]]; do
	case $1 in
		--check) check=1 ;;
		--library) library_only=1 ;;
		--install) install=1 ;;
		# --wap <native wap>: with the tools beside it (a test's own tools_built), so a test takes no second job slot
		--wap) given_wap=$2; shift ;;
		--help | -h) sed -n '2,16p' "$0" | sed 's/^# //'; exit 0 ;;
		*) echo "certify: no option $1 (--check, --library, --install, --wap, --help)" >&2; exit 2 ;;
	esac
	shift
done
[[ -n $check ]] || [[ -f $KEY ]] || { echo "certify: no certificate key $KEY: certificates are signed on the Mac only" >&2; exit 1; }
programs=()
[[ -n $check && $# == 0 ]] && set -- $(grep -rlE "$WAP_LAW_LINE" "$tree/test" "${sources[@]}" | grep '\.wap$')
for program in "${@:-${DEFAULT_PROGRAMS[@]}}"; do
	if [[ -d $program ]]; then programs+=("$program"/*.wap); elif [[ -f $program ]]; then programs+=("$program"); else echo "certify: no program or folder $program" >&2; exit 2; fi
done
# the tree's native wap with its tools beside it (test/wap/compile.sh), sourced in a function so it reads none of these arguments
tree_wap() { source "$tree/test/wap/compile.sh" >/dev/null && tools_built; }
wap=${given_wap:-$(set +e; tree_wap)}
seed=$(dirname "$wap")/wap-seed
mkdir -p "$tree/data"
if [[ -n $check ]]; then
	work=$tree/data/certify-check; mkdir -p "$work"
	for script in $(grep -lE "$WAP_LAW_LINE" "$tree"/test/wap/*.sh); do heredoc_programs "$script" "$work"; done
	programs+=($(grep -lE "$WAP_LAW_LINE" "$work"/*.wap 2>/dev/null || true))
	mismatches=0
	for program in "${programs[@]}"; do
		own=$work/$(basename "$program" .wap).certs; rm -f "$own"
		verify() { { "$wap" "$seed/verify.wasm" --seed "$seed" --certificates --certify "$own" "$@" "$program" 2>&1 || true; } | verdicts; }
		cold=$(verify --again)
		warm=$(verify --signed "$seed/${WAP_CERTIFIED[0]}")
		if [[ $cold == "$warm" ]]; then echo "same  $program"; else mismatches=1; echo "DIFF  $program"; { diff <(echo "$cold") <(echo "$warm") || true; } | sed 's/^/    /'; fi
	done
	exit $mismatches
fi

given=()
# certified <file> <program>…: the programs verified in turn into the file, each given the ones the file holds so far
certified() {
	local file=$1 program; shift
	rm -f "$file" "$file$KEPT_ENDING"
	for program; do "$wap" --seconds "$VERIFY_SECONDS" "$seed/verify.wasm" --seed "$seed" --certificates "${given[@]}" --certify "$file" "$program" >/dev/null 2>&1 || true; done
	[[ -f $file ]]
}
# signed <signature> <file>…: the files, one after the other, signed by one signature, checked as wap verify checks it
signed() {
	local signature=$1; shift
	cat "$@" | ssh-keygen -Y sign -q -f "$KEY" -n "$NAMESPACE" >"$signature.new" &&
		cat "$@" | ssh-keygen -Y verify -f "$signers" -I "$SIGNER" -n "$NAMESPACE" -s "$signature.new" >/dev/null &&
		mv -f "$signature.new" "$signature"
}
# ordered <module>: the library modules it uses (`use a.b` is lib/a/b.wap), each before the modules using it, then itself
ordered=() visiting=()
ordered() {
	[[ " ${ordered[*]} ${visiting[*]} " == *" $1 "* ]] && return
	visiting+=("$1")
	local used
	for used in $(grep -oE '^use [A-Za-z_][A-Za-z0-9_.]*' "$1" | cut -c5-); do
		used=${used#lib.}
		[[ -f $tree/lib/${used//.//}.wap ]] && ordered "$tree/lib/${used//.//}.wap"
	done
	ordered+=("$1")
}

if [[ -z $library_only ]]; then
	types=$tree/data/types.certs.so-far
	certified "$types" "${programs[@]}" || { echo "certify: no program answered a question" >&2; exit 1; }
	kept=(); [[ -f $types$KEPT_ENDING ]] && kept=("$types$KEPT_ENDING")
	signed "$types.sig" "$types" "${kept[@]}"
	mv -f "$types" "$seed/${WAP_CERTIFIED[0]}" && mv -f "$types.sig" "$seed/${WAP_CERTIFIED[1]}"
	rm -f "$seed/${WAP_CERTIFIED[2]}"; [[ -z ${kept[*]} ]] || mv -f "${kept[0]}" "$seed/${WAP_CERTIFIED[2]}"
	[[ -z $install ]] || wap_certified_copied "$seed" "$installed"
	echo "certify: the types module's certificates from ${#programs[@]} programs, $(wc -c <"$seed/${WAP_CERTIFIED[0]}" | tr -d ' ') bytes, signed, in $seed${install:+ and $installed}"
fi
given=(); [[ -f $seed/${WAP_CERTIFIED[0]} ]] && given=(--signed "$seed/${WAP_CERTIFIED[0]}")

find "${sources[@]}" -name '*.certs' -delete
while IFS= read -r module; do ordered "$module"; done < <(find "${sources[@]}" -name '*.wap' -not -path '*/examples/*' | LC_ALL=C sort)
for module in "${ordered[@]}"; do
	certified "${module%.wap}.certs" "$module" || echo "certify: ${module#"$tree"/} was not verified to its end: no certificates" >&2
done
cd "$tree"
library=($(wap_modules_certified .))
signed "$WAP_LIBRARY_SIGNATURE" $(for part in "${library[@]}"; do wap_part_at . "$part"; done)
# the library's certificates go where the types module's went: the tree's built seed, with --install the installed one
wap_certified_copied "$tree" "$seed" && { [[ -z $install ]] || wap_certified_copied "$tree" "$installed"; }
echo "certify: ${#library[@]} library modules certified, signed by $WAP_LIBRARY_SIGNATURE, in $seed${install:+ and $installed}"
