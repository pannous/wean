#!/usr/bin/env bash
# test/backend/plugin.sh [--narrow]: modules that a running lean loads compiled (test/backend/plugin), built and used by wean and by Lean: what they
# compute, which initializers run and in what order, by a plain import, by --plugin and by --load-dynlib.
# A package's modules may be named as wean's own, but for those below `wean`.
# A line for each part that is not as it should be. Exit: 0 all right, 1 otherwise.
set -uo pipefail
package=plugin
. "$(dirname "$0")/beside.sh"
case $(uname) in Darwin) ending=dylib ;; *) ending=so ;; esac
registry=.lake/build/lib/libplugins_Registry.$ending
basic=.lake/build/lib/lean/plugins_Registry_Basic.$ending

# where the package lies differs, and how long lake took
said() { sed -E "s|$made/[a-z]*|HERE|g;s/ \([0-9.]+m?s\)//"; }
imported() { within "$1" lake lean "$2" | said; }
called() { within "$1" lake env lean "${@:2}" | said; }

prepareBoth
for file in Use UseFailing UseLake; do expect "$file.lean, its modules compiled" "$(imported lean $file.lean)" "$(imported wean $file.lean)"; done
for how in "" "--plugin=$registry" "--load-dynlib=$registry"; do
  for file in Late UseFailing Own; do
    expect "$file.lean ${how:-without a library}" "$(called lean ${how:+"$how"} $file.lean)" "$(called wean ${how:+"$how"} $file.lean)"
  done
done
fits=$(called wean "--plugin=$registry" Late.lean)
expect "a library given twice" "$fits" "$(called wean "--plugin=$registry" "--plugin=$registry" Late.lean)"
expect "a library with a module that is there already" "error: error loading library, HERE/$registry: its module Registry.Basic is in HERE/$basic already" \
  "$(called wean "--load-dynlib=$basic" "--load-dynlib=$registry" Late.lean)"
makeStale "$made/wean/$registry"
expect "lake build with a library of another wean" "Build completed successfully" "$(rebuilt wean)"
expect "a library of another wean" "wean was made again: linking HERE/$registry anew"$'\n'"$fits" "$(called wean "--plugin=$registry" Late.lean)"
expect "the same library again" "$fits" "$(called wean "--plugin=$registry" Late.lean)"
# modules by the names of wean's own: in a small program, in one on all of Lean, in a file, and of no package
for name in small onLean; do expect "names of wean's own, $name" "$(within lean .lake/build/bin/$name)" "$(within wean .lake/build/bin/$name)"; done
# what a program that is a module initializes at its start, and what when it loads its modules as the compiler does
for name in phases phasesAlone; do expect "initializers of the program $name" "$(within lean lake env .lake/build/bin/$name)" "$(within wean lake env .lake/build/bin/$name)"; done
expect "names of wean's own, in a file" "$(imported lean UseSame.lean)" "$(imported wean UseSame.lean)"
# an older wean may still be there with its library, which the library made on it names; the names of wean's own ask for the most memory
runtime=.lake/build/lib/libplugins_Runtime.$ending
fits=$(imported wean UseSame.lean)
ln -sfn "$(dirname "$bin")/lib/lean" "$made/older"
makeStale "$made/wean/$runtime"
OWN=$place/wean/lib/lean OLDER=$made/older LC_ALL=C perl -pi -e 's/^folder\t\K\Q$ENV{OWN}\E$/$ENV{OLDER}/' "$made/wean/$runtime"
expect "a library of an older wean that is still there" "$fits" "$(imported wean UseSame.lean | grep -v '^wean was made again')"
expect "the folder of the older wean is named" 1 "$(LC_ALL=C grep -ac "^folder.*$made/older" "$made/wean/$runtime")"
alone() {
  within "$1" lean -R alone -o alone/Runtime/Memory.olean alone/Runtime/Memory.lean
  within "$1" env LEAN_PATH=alone lean UseAlone.lean
}
expect "names of wean's own, of no package" "$(alone lean)" "$(alone wean)"
expect "a module of the name of one of the runtime" "uncaught exception: wean.Runtime.Memory: modules whose names begin with wean are wean's own" \
  "$(within wean lake build taken | grep '^uncaught')"
finish
