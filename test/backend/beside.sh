# test/backend/beside.sh, for the tests that build a package of this folder by wean and by Lean and compare what the two say (source it):
#   package=<folder>; . "$(dirname "$0")/beside.sh"
TREE=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
bin=$TREE/data/lean/wean/bin
shipped=$HOME/.elan/toolchains/leanprover--lean4---v$(sed 's/.*:v//' "$TREE/wean/lean-toolchain")/bin
made=$TREE/data/lean/programs/$package
# where the two are built
built=$made/wean/.lake/build

prepare() { # <who> <folder of the commands>: the package built in a folder of its own
  rm -rf "${made:?}/$1"
  mkdir -p "$made/$1"
  cp -R "$TREE/test/backend/$package/." "$made/$1"
  (cd "$made/$1" && PATH=$2:$PATH lake build) >"$made/$1.log" 2>&1 || { echo "not built by $1:"; tail -n 20 "$made/$1.log"; exit 1; }
}
prepareBoth() {
  prepare lean "$shipped" &
  prepare wean "$bin"
  wait $! || exit 1
}
# in the package's folder, with the commands of who built it
within() { # <who> <command>…
  local commands=$bin
  [ "$1" = wean ] || commands=$shipped
  (cd "$made/$1" && PATH=$commands:$PATH "${@:2}" 2>&1)
}
# as if a file had been made by another wean: only the stamp tells them apart, the first text of the library's index behind the eight bytes
# of its length
makeStale() { # <file>
  local index=$TREE/data/lean/wean/library.index stamp
  stamp=$(tail -c +9 "$index" | head -c "$(od -An -tu8 -N8 "$index" | tr -d ' ')")
  LC_ALL=C perl -pi -e "s/$stamp/'9' x length(\$&)/ge" "$1"
}
# whether lake makes something again
rebuilt() { within "$1" lake build | grep -E 'Built |Build ' | sed 's/ (.*//'; }

checks=0 failed=0
expect() { # <what> <wanted> <given>
  checks=$((checks + 1))
  [ "$2" = "$3" ] && return
  printf 'differs: %s\n%s\n' "$1" "$(diff <(echo "$2") <(echo "$3"))"
  failed=1
}
finish() {
  [ $failed = 0 ] && echo "$checks alike"
  exit $failed
}
