#!/usr/bin/env bash
# certificates.sh sign [--benevolent] <file>…     signs files of records or indexes that wean's own scripts made here (test/certificates),
#                                                 never one that came from elsewhere. wean's signature goes to <file>.sig
# certificates.sh verify [--benevolent] <file>…   says for each file whose signature holds. Without --benevolent only wean's counts.
#                                                 Exit: 0 all right, 1 otherwise
# Two keys, two meanings (notes/benevolent-trust.md): wean's is private, on one Mac only; the benevolent one is public on
# purpose, probes/certificates/benevolent_key, so its signature, in <file>.benevolent.sig, says that someone of good will checked, not
# who. The public halves are in probes/certificates/allowed_signers.
set -euo pipefail
WEAN=wean
BENEVOLENT=benevolent
WEAN_KEY=$HOME/.ssh/wean_certificates
tree=$(cd "$(dirname "$0")/.." && pwd)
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
command=${1-}; shift || true
signer=$WEAN accepted=("$WEAN")
if [ "${1-}" = --benevolent ]; then signer=$BENEVOLENT; accepted+=("$BENEVOLENT"); shift; fi
[ $# -gt 0 ] || command=
case $command in
sign | verify) failed=0; for file; do "$command" "$file" || failed=1; done; exit $failed ;;
*) sed -n '2,/^set /s/^# //p' "$0"; exit 2 ;;
esac
