#!/usr/bin/env bash
# test/backend/plugin.sh: modules that a running lean loads compiled (test/backend/plugin), built and used by wean and by Lean: what they
# compute, which initializers run and in what order, by a plain import, by --plugin and by --load-dynlib.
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
finish
