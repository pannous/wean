#!/usr/bin/env bash
# certificates.sh sign [--benevolent] <file>…     signs files of records or indexes that wean's own scripts made here (test/certificates),
#                                                 never one that came from elsewhere. wean's signature goes to <file>.sig
# certificates.sh verify [--benevolent] <file>…   says for each file whose signature holds. Without --benevolent only wean's counts.
#                                                 Exit: 0 all right, 1 otherwise
# certificates.sh answer [--wax <program>] [--library <folder>]… <program.wax> <records.jsonl> [<proof.lean>…]
#                                                 has Wax write the laws it leaves open as questions, has wean and Lean each check the
#                                                 proofs, and signs the records with wean's key. A proof file imports `Exported`, may import
#                                                 `Bridge` and the files before it (`import Proofs.<name>`), and proves a question by a theorem
#                                                 of any name that states `type_of% @Wax.«question <digest>»`. What no file proves is tried with
#                                                 Lean's tactics. Read a file that comes from elsewhere first: compiling Lean runs its code.
#                                                 --wax: another Wax than the installed one; --library: compiled modules the proofs import.
#                                                 Exit: 0 all answered, 1 some are open (named), and only the others have a record
# certificates.sh check [--library <folder>]… <export.lean> <records.jsonl> [<proof.lean>…]
#                                                 the same for a file that Wax exported already, without a signature
# certificates.sh prove [--library <folder>]… <proof.ndjson> --theorem <name> [<option>…] <module>
#                                                 whether a file from someone who may lie proves what the module states, by wean's kernel and by
#                                                 Lean's, which have to agree (notes/foolproof-certificates.md). No signature counts. --library:
#                                                 where the compiled module is; the options are those of `certificates prove`.
#                                                 Exit: 0 proven, 1 not proven, 2 wrong use, 3 undecided at a limit, 4 the kernels disagree
# Two keys, two meanings (notes/benevolent-trust.md): wean's is private, on one Mac only; the benevolent one is public on
# purpose, probes/certificates/benevolent_key, so its signature, in <file>.benevolent.sig, says that someone of good will checked, not
# who. The public halves are in probes/certificates/allowed_signers.
set -euo pipefail
WEAN=wean
BENEVOLENT=benevolent
WEAN_KEY=$HOME/.ssh/wean_certificates
tree=$(cd "$(dirname "$0")/.." && pwd)
program=$tree/probes/certificates
modules=$program/.lake/build/lib/lean
wean=$tree/data/lean/wean/bin/lean
shipped=$HOME/.elan/toolchains/leanprover--lean4---v$(sed 's/.*:v//' "$tree/wean/lean-toolchain")/bin/lean
work=$tree/data/certificates/answers
signers=$tree/probes/certificates/allowed_signers
shared=$tree/probes/certificates/benevolent_key
# a key, a name and a namespace each, so that neither signature passes for the other
keyOf() { # <signer>
	[ "$1" = "$BENEVOLENT" ] || { echo "$WEAN_KEY"; return; }
	# ssh-keygen takes no key that others may read, and git does not keep a file's mode
	mkdir -p "$tree/data/certificates" && install -m 600 "$shared" "$tree/data/certificates/benevolent_key" && echo "$tree/data/certificates/benevolent_key"
}
namespaceOf() { echo "$1-certificate"; }
signatureOf() { # <file> <signer>
	case $2 in "$WEAN") echo "$1.sig" ;; *) echo "$1.$2.sig" ;; esac
}
signedBy() { # <signer>
	case $1 in
	"$WEAN") echo "signed by $1, with its private key" ;;
	*) echo "signed by $1: used the benevolent key, which is public, so it rests on good will and not on wean" ;;
	esac
}
holds() { # <file> <signer>
	local signature; signature=$(signatureOf "$1" "$2")
	[ -f "$signature" ] && ssh-keygen -Y verify -q -f "$signers" -I "$2" -n "$(namespaceOf "$2")" -s "$signature" <"$1" 2>/dev/null
}
verify() { # <file>
	local signer
	for signer in "${accepted[@]}"; do
		if holds "$1" "$signer"; then echo "$1: $(signedBy "$signer")"; return; fi
	done
	echo "certificates.sh: $1 has no signature that counts here (${accepted[*]}), or was changed" >&2
	if holds "$1" "$BENEVOLENT"; then echo "certificates.sh: its benevolent signature holds; --benevolent takes it" >&2; fi
	return 1
}
sign() { # <file>
	local signature; signature=$(signatureOf "$1" "$signer")
	ssh-keygen -Y sign -q -f "$(keyOf "$signer")" -n "$(namespaceOf "$signer")" <"$1" >"$signature.new" && mv "$signature.new" "$signature"
	holds "$1" "$signer" || { echo "certificates.sh: the signature of $1 does not hold: the key is not the one in $signers" >&2; return 1; }
	echo "$1: $(signedBy "$signer")"
}
wrong() { sed -n '2,/^set /s/^# //p' "$0"; exit 2; }
fail() { echo "certificates.sh: $*" >&2; return 1; }
absolute() { [ -e "$1" ] || { fail "there is no $1"; return; }; echo "$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"; }
options() { # <argument>…: sets wax, library and arguments
	wax=wax library=
	while [[ ${1-} == --* ]]; do
		[ $# -ge 2 ] || wrong
		case $1 in --wax) wax=$2 ;; --library) library+=:$(absolute "$2") || exit ;; *) wrong ;; esac
		shift 2
	done
	[ $# -ge 2 ] || wrong
	# so that no program or proof named in the wrong place is written over
	[[ $2 == *.jsonl ]] || { fail "the records go to a .jsonl file, not to $2"; exit 2; }
	arguments=("$@")
}
leanOf() { case $1 in "$WEAN") echo "$wean" ;; *) echo "$shipped" ;; esac; }
kernelOf() { # <checker>: the file that holds its kernel
	case $1 in "$WEAN") echo "$(dirname "$wean")/wean.cwasm" ;; *) ls "$(dirname "$shipped")"/../lib/lean/libleanshared.{dylib,so} 2>/dev/null ;; esac
}
compiled() { # <lean> <proof.lean>…: the export, the bridge and the proofs, in the folder they are in
	local lean=$1 proof name; shift
	LEAN_PATH=$PWD "$lean" -o Exported.olean Exported.lean && LEAN_PATH=$PWD "$lean" -R "$program" -o Bridge.olean "$program/Bridge.lean" || return
	for proof; do name=$(basename "$proof" .lean); LEAN_PATH=$PWD$library "$lean" -o "Proofs/$name.olean" "Proofs/$name.lean" || return; done
}
prepare() { # <folder> <checker> <proof.lean>…: all that is to be checked, compiled by that checker in a folder of its own
	local folder=$1/$2 lean; lean=$(leanOf "$2"); shift 2
	mkdir -p "$folder/Proofs" && cp "$folder/../Exported.lean" "$folder/" && { [ $# = 0 ] || cp "$@" "$folder/Proofs/"; } && cd "$folder" || return 1
	compiled "$lean" "$@" >compiled.log 2>&1 || { tail -n 40 compiled.log >&2; fail "$lean does not compile this"; }
}
certify() { # <folder> <checker> [--proofs <module>]…: 0 with all questions answered, by the proofs or else by tactics
	local folder=$1 who=$2 status=0; shift 2
	LEAN_PATH=$folder/$who:$modules$library "$(leanOf "$who")" --run "$program/Certify.lean" "$folder/Exported.lean" "$who" "$folder/records.jsonl" "$@" \
		"$(kernelOf "$who")" "$program/Certify.lean" "$modules"/Certificates/{Sha256,Fingerprint,Axioms,Record}.olean >"$folder/$who.log" 2>&1 || status=$?
	sed "s/^/$who: /" "$folder/$who.log" >&2
	return $status
}
check() { # <export.lean> <records.jsonl> <proof.lean>…
	local asked records=$2 folder who proof failed=0 named=(); asked=$(absolute "$1") || return; shift 2
	local proofs=(); for proof; do proofs+=("$(absolute "$proof")") || return; named+=(--proofs "Proofs.«$(basename "$proof" .lean)»"); done
	(cd "$program" && "$(dirname "$wean")/lake" build Certificates) >"$tree/data/certificates/build.log" 2>&1 || { tail -n 20 "$tree/data/certificates/build.log" >&2; return 1; }
	mkdir -p "$work" && folder=$(mktemp -d "$work/$(basename "$asked" .lean).XXXXXX") && cp "$asked" "$folder/Exported.lean" || return
	for who in "$WEAN" lean; do (prepare "$folder" "$who" ${proofs[@]+"${proofs[@]}"}) || return; done
	for who in "$WEAN" lean; do
		{ [ ${#named[@]} != 0 ] && certify "$folder" "$who" "${named[@]}"; } || certify "$folder" "$who" || failed=1
		[ -f "$folder/records.jsonl" ] || { fail "$who wrote no records"; return; }
	done
	# only what both have checked
	python3 -I -c 'import json, sys
for line in sys.stdin:
    if {checker["name"] for checker in json.loads(line)["checkers"]} == set(sys.argv[1:]): sys.stdout.write(line)' "$WEAN" lean <"$folder/records.jsonl" >"$records" || return
	echo "$records: $(wc -l <"$records" | tr -d ' ') questions answered, checked by $WEAN and by lean"
	return $failed
}
answer() { # <program.wax> <records.jsonl> <proof.lean>…
	# --again: a proof that Wax takes from a certificate of its own would stand in the export as an axiom
	local source asked; source=$(absolute "$1") || return
	mkdir -p "$work" && asked=$(mktemp -d "$work/export.XXXXXX")/$(basename "$source" .wax).lean || return
	"$wax" verify --again --lean "$asked" --questions "$source" >"$asked.log" 2>&1 || true
	[ -s "$asked" ] || { tail -n 20 "$asked.log" >&2; fail "$wax exports nothing of $source"; return; }
	grep -q '^theorem «question ' "$asked" || { fail "$wax leaves no question of $source open"; return; }
	local failed=0; shift; check "$asked" "$@" || failed=1
	[ -s "$1" ] || { fail "nothing is signed"; return; }
	sign "$1" || return
	return $failed
}
programBy() { # <checker>: the program with that kernel, built in a folder of its own
	local folder=$tree/data/certificates/program-$1 bin; bin=$(dirname "$(leanOf "$1")")
	mkdir -p "$folder" && ln -sfn "$program"/{Certificates,Certificates.lean,Main.lean,lakefile.toml,lean-toolchain} "$folder/" &&
		(cd "$folder" && PATH=$bin:$PATH lake build) >"$folder.log" 2>&1 || { tail -n 20 "$folder.log" >&2; fail "the program of $1 was not built"; return; }
	echo "$folder/.lake/build/bin/certificates"
}
prove() { # [--library <folder>]… <proof.ndjson> <argument>…
	local folders= byWean byLean
	while [ "${1-}" = --library ]; do [ $# -ge 2 ] || wrong; folders+=$(absolute "$2"): || exit 2; shift 2; done
	[ $# -ge 4 ] || wrong
	{ : 3>&1; } 2>/dev/null || { fail "there is nowhere to say the answer: standard output is closed" || exit 2; }
	byWean=$(programBy "$WEAN") && byLean=$(programBy lean) || exit 2
	LEAN_PATH=${folders%:} PATH=$(dirname "$wean"):$PATH "$byWean" prove "$1" --kernel "$byLean" "${@:2}"
}
command=${1-}; shift || true
signer=$WEAN accepted=("$WEAN")
if [ "${1-}" = --benevolent ]; then signer=$BENEVOLENT; accepted+=("$BENEVOLENT"); shift; fi
[ $# -gt 0 ] || command=
case $command in
sign | verify) failed=0; for file; do "$command" "$file" || failed=1; done; exit $failed ;;
prove) prove "$@" ;;
answer | check) options "$@"; "$command" "${arguments[@]}" ;;
*) wrong ;;
esac
