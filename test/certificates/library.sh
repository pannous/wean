#!/usr/bin/env bash
# library.sh <number>/<parts> [<module>…]: one part of a certificate for every theorem of Lean's library, of the packages of others and of
# Mathlib (notes/certificates-library.md). Without modules: all of them. All of Lean's library, and an index of it, in one command:
#   library.sh 1/1 Init Std Lean Lake.All
# Two checkers go through each part: wean's kernel, and Lean's own as Lean ships it. Their records go to data/certificates/<part>/{wean,lean}/,
# a file for each module, so a second run goes on where the first stopped. At the end they stand packed in data/certificates/<part>.tar.xz,
# the index of a whole in data/certificates/<part>.index. The counts go to notes/cloud/results/<part>.md.
# Mathlib and its packages stand in data/certificates/mathlib, with the module files that its makers built; nothing of it is compiled here.
# Without Mathlib the packages are those that test/backend/packages.sh built by Lean's lake.
set -uo pipefail
MATHLIB=https://github.com/leanprover-community/mathlib4.git
MATHLIB_TAG=v4.34.1
MATHLIB_REVISION=d13f23b723b8a846827a245b89c10fc7d3f11612
PACKAGES=(Batteries Plausible Qq Cli LeanSearchClient Aesop ImportGraph ProofWidgets)
MODULES=(Init Std Lean Lake.All "${PACKAGES[@]}" Mathlib)
# each has a `main` of its own, so each is laid on Lean's library alone
PROGRAMS=(LakeMain Leanc LeanChecker LeanIR)
# what one process may take of the machine
GIGABYTES_EACH=4
CAUSES_SHOWN=100

die() { echo "library.sh: $*" >&2; exit 2; }
[[ ${1:-} =~ ^([1-9][0-9]*)/([1-9][0-9]*)$ ]] || { sed -n '2,11p' "$0" | cut -c3- >&2; exit 2; }
number=${BASH_REMATCH[1]} parts=${BASH_REMATCH[2]}
shift
name=certificates-${*:+$(IFS=-; echo "$*")-}$number-of-$parts
[ $# -eq 0 ] || MODULES=("$@")
tree=$(cd -P "$(dirname "$0")/../.." && pwd -P); cd "$tree" || exit 2
# where the program's sources and its lakefile are
sources=$tree/probes/certificates
ground=$tree/data/certificates mathlib=$tree/data/certificates/mathlib
results=$tree/notes/cloud/results/$name.md
version=$(sed 's/.*:v//' wean/lean-toolchain)
shipped=$HOME/.elan/toolchains/leanprover--lean4---v$version/bin
# named once, as others may commit while this runs
wean="wean $(git log -1 --format=%h -- wean)"
checkerOf() { case $1 in wean) echo "$wean" ;; lean) echo "lean $version" ;; esac; }
binOf() { case $1 in wean) echo "$tree/data/lean/wean/bin" ;; lean) echo "$shipped" ;; esac; }
# the Mac is shared: one process there, a machine of the cloud is all ours
case $(uname) in
Darwin) runners=1 ;;
*)
	cores=$(nproc) memory=$(awk '/MemTotal/ { print int($2 / 1000000) }' /proc/meminfo)
	runners=$((memory / GIGABYTES_EACH < cores ? memory / GIGABYTES_EACH : cores))
	;;
esac
mkdir -p "$ground/$name"

# Lean's own lake fetches what Mathlib's makers built, and the few modules of the packages that they did not
inMathlib() { (cd "$mathlib" && PATH=$shipped:$PATH "$@"); }
modules=
if [[ " ${MODULES[*]} " == *" Mathlib "* ]]; then
	[ -d "$mathlib/.git" ] || git clone -q --depth 1 --branch "$MATHLIB_TAG" "$MATHLIB" "$mathlib" || die "Mathlib cannot be fetched"
	[ "$(git -C "$mathlib" rev-parse HEAD)" = "$MATHLIB_REVISION" ] || die "$MATHLIB_TAG is no longer $MATHLIB_REVISION"
	[ -f "$ground/fetched" ] || { inMathlib lake exe cache get && inMathlib lake build "${PACKAGES[@]}" && touch "$ground/fetched"; } >"$ground/fetch.log" 2>&1 ||
		{ tail -n 30 "$ground/fetch.log" >&2; die "the built modules cannot be fetched"; }
	modules=$(inMathlib lake env printenv LEAN_PATH) || die "no LEAN_PATH"
	# each checker finds Lean's own library beside itself
	modules=$(tr : '\n' <<<"$modules" | grep -v "^${shipped%/bin}/" | paste -sd : -)
else
	mkdir -p "$mathlib"
	for built in "$tree"/data/packages/lean/*/.lake/build/lib/lean; do [ ! -d "$built" ] || modules+=${modules:+:}$built; done
fi

# the same sources for each checker, built by its own lake in a folder of its own
for side in wean lean; do
	mkdir -p "$ground/program-$side"
	ln -sfn "$sources"/{Certificates,Certificates.lean,Main.lean,lakefile.toml,lean-toolchain} "$ground/program-$side/"
	(cd "$ground/program-$side" && PATH=$(binOf $side):$PATH lake build) >"$ground/build-$side.log" 2>&1 || { tail -n 30 "$ground/build-$side.log" >&2; die "the program of $side was not built"; }
done
# the file with the kernel: wean's program runs on the one of wean, Lean's own has the kernel linked from the toolchain
kernelOf() { case $1 in wean) echo "$(binOf wean)/wean.cwasm" ;; lean) echo "$shipped/../lib/lean/libleancpp.a" ;; esac; }
programOf() { echo "$ground/program-$1/.lake/build/bin/certificates"; }

# says at the end what the largest process of a command took of the machine
measured() {
	python3 -c 'import resource, subprocess, sys
code = subprocess.call(sys.argv[1:])
unit = 1 << 20 if sys.platform == "darwin" else 1 << 10
print("peak", resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss // unit, "MB", flush=True)
sys.exit(code if code >= 0 else 128 - code)' "$@"
}
certify() { # <wean|lean> <write|survey> <argument>…
	local side=$1 what=$2
	shift 2
	(cd "$mathlib" && PATH=$(binOf "$side"):$PATH LEAN_PATH=$modules measured nice "$(programOf "$side")" "$what" "$ground/$name/$side" --checker "$(checkerOf "$side")" --runs "$(kernelOf "$side")" --runs "$(programOf "$side")" "$@")
}
write() { # <wean|lean> <part>/<parts> <argument>…
	local side=$1 share=$2
	shift 2
	certify "$side" write --part "$share" "$@"
}
seconds=()
failed=0
for side in wean lean; do
	start=$(date +%s)
	# once, for all processes that follow
	certify $side survey "${MODULES[@]}" >"$ground/$name-$side-survey.log" 2>&1 || failed=$((failed + 1))
	running=()
	for ((i = 0; i < runners; i++)); do
		write $side $(((number - 1) * runners + i + 1))/$((parts * runners)) "${MODULES[@]}" >"$ground/$name-$side-$i.log" 2>&1 &
		running+=($!)
	done
	for process in "${running[@]}"; do wait "$process" || failed=$((failed + 1)); done
	if [ "$number" = 1 ] && [[ " ${MODULES[*]} " == *" Lake.All "* ]]; then
		for program in "${PROGRAMS[@]}"; do write $side 1/1 --of "$program" "$program" >"$ground/$name-$side-$program.log" 2>&1 || failed=$((failed + 1)); done
	fi
	seconds+=("$side $(($(date +%s) - start)) s")
done
# a whole becomes an index; a part has imports that other parts checked, so its checkers are only compared
if [ "$parts" = 1 ]; then
	task=(index "$ground/$name.index")
else task=(compare); fi
"$(programOf lean)" "${task[@]}" "$ground/$name/wean" "$ground/$name/lean" >"$ground/$name-findings.log" 2>&1 || failed=$((failed + 1))
[ "$parts" != 1 ] || "$(programOf lean)" count "$ground/$name.index" >>"$ground/$name-findings.log" 2>&1 || failed=$((failed + 1))
tar -C "$ground" --exclude="*.survey" -cJf "$ground/$name.tar.xz" "$name"
{
	echo "# certificates: ${MODULES[*]}, part $number of $parts"
	echo
	echo "By $(checkerOf wean) and $(checkerOf lean), $(uname -sm), $runners processes at a time: ${seconds[*]}; $failed failed. $(date '+%F %T')."
	echo
	echo '```'
	head -n $CAUSES_SHOWN "$ground/$name-findings.log"
	for log in "$ground/$name"-{wean,lean}-*.log; do echo "${log##*/}:"; head -n 2 "$log"; tail -n 2 "$log"; done
	echo "packed: $(wc -c <"$ground/$name.tar.xz") bytes"
	[ ! -d "$mathlib/.lake" ] || echo "module files: $(find -L "$mathlib" -name '*.olean*' ! -name '*.hash' -printf '%f %s\n' | awk '{ kind = $1; sub(/.*\.olean/, "olean", kind); sum[kind] += $2; n[kind]++ } END { for (kind in sum) printf "%d %s, %d MB; ", n[kind], kind, sum[kind] / 1000000 }')"
	echo '```'
} >"$results.new"
mv "$results.new" "$results"
cat "$results"
[ "$failed" -eq 0 ]
