#!/usr/bin/env bash
# certificates.sh sign <file>…     <file>.sig beside each file of records or index: wean's word that its checkers checked what stands there.
#                                  Only for files that wean's own scripts made (test/certificates), never for one that came from elsewhere
# certificates.sh verify <file>…   whether the signature is wean's and the file unchanged. Exit: 0 all right, 1 otherwise
# The private key is on one Mac only and never in git; the public one is in probes/certificates/allowed_signers.
set -euo pipefail
KEY=$HOME/.ssh/wean_certificates
SIGNER=wean
NAMESPACE=wean-certificate
signers=$(cd "$(dirname "$0")/.." && pwd)/probes/certificates/allowed_signers
verify() { # <file>
	ssh-keygen -Y verify -q -f "$signers" -I "$SIGNER" -n "$NAMESPACE" -s "$1.sig" <"$1" || { echo "certificates.sh: $1 has no signature of wean's, or was changed" >&2; return 1; }
}
sign() { # <file>
	ssh-keygen -Y sign -q -f "$KEY" -n "$NAMESPACE" <"$1" >"$1.sig" && verify "$1"
}
command=${1-}; shift || true
case $command in
sign | verify) for file; do "$command" "$file"; done ;;
*) sed -n '2,/^set /s/^# //p' "$0"; exit 2 ;;
esac
