#!/usr/bin/env bash
# `wap usage <word> [file|folder]` and `wap rename <word> <new> [file|folder]` (wiki/cli.md "Uses and renames"): every
# definition and use of a word as the compiler binds it, overloads and same-named locals apart; a rename rewrites exactly
# those places. Run it with bash test/wap/test_usage.sh
source "$(dirname "$0")/compile.sh"
[ -n "${wap:-}" ] && command -v wasm2c >/dev/null || { echo "⊘ no wasm2c: skipped"; exit 0; }
# the tree's native wap compile.sh built once for the compiler under test, its tools beside it (tools_built)
native_wap=$(tools_built) || exit 1
project="$stage/project"
mkdir -p "$project"
cat >"$project/a.wap" <<'WAP'
# area is a word: area(x) in a comment stays
area(r: int): int := r * r
area(w: text): int := #w
total(): int := {
	area = 3
	area + 1
}
héllo := area(4) + area("ab") # area
print(total() + héllo)
WAP
cat >"$project/b.wap" <<'WAP'
use "a.wap"
print(area(5))
WAP
run_in_project() { (cd "$project" && "$native_wap" "$@" 2>&1; echo "exit $?"); }
check "usage tells the overloads and the local apart, a group each" "$(run_in_project usage area a.wap)" "a.wap:2:1: definition
a.wap:8:10: use

a.wap:3:1: definition
a.wap:8:20: use

a.wap:5:2: definition
a.wap:6:2: use
exit 0"
check "usage of a name used in another file lists it there, the folder by default" "$(run_in_project usage area)" "a.wap:2:1: definition
a.wap:8:10: use
b.wap:2:7: use

a.wap:3:1: definition
a.wap:8:20: use

a.wap:5:2: definition
a.wap:6:2: use
exit 0"
check "usage --at keeps the group written at that place" "$(run_in_project usage --at a.wap:8:21 area a.wap)" "a.wap:3:1: definition
a.wap:8:20: use
exit 0"
check "a word written nowhere is said and fails" "$(run_in_project usage nowhere a.wap)" "nowhere is not written in a.wap
exit 1"
cp "$project/a.wap" "$project/original.wap"
check "rename --at rewrites one overload and its uses, the comments and layout kept" "$(run_in_project rename --at a.wap:3:1 area size a.wap; sed -n '1p;3p;8p' "$project/a.wap")" "exit 0
# area is a word: area(x) in a comment stays
size(w: text): int := #w
héllo := area(4) + size(\"ab\") # area"
check "rename of a local leaves the functions of its name" "$(cp "$project/original.wap" "$project/a.wap"; run_in_project rename --at a.wap:6:2 area whole a.wap; sed -n '2,3p;5,6p' "$project/a.wap")" "exit 0
area(r: int): int := r * r
area(w: text): int := #w
	whole = 3
	whole + 1"
check "rename needs the word and the new word" "$(run_in_project rename area)" "wap: it is wap rename [--at <file:line:col>] <word> <new> [<file|folder>]
exit 2"
check "usage refuses an option it has not" "$(run_in_project usage --nope area a.wap)" "wap: --nope is no option of this command; it is wap usage [--at <file:line:col>] <word> [<file|folder>]
exit 2"
check "usage without arguments says how it is called" "$(run_in_project usage)" "wap: it is wap usage [--at <file:line:col>] <word> [<file|folder>]
exit 2"
check "usage and rename are in the help" "$("$native_wap" help | grep -c -e '^  wap usage ' -e '^  wap rename ')" "2"
# `wap apply [check] <rules.wap> [<file|folder>]` and `wap fix [check] [<file|folder>]` (wiki/cli.md "Formatting"): a rule
# file's rules alone written in place, comments and layout kept; wap fix, format's canonical words and dotted uses, then
# the layout
cat >"$project/c.wap" <<'WAP'
import math   # a comment stays
x = 2 × 3
print(twice  x)
WAP
cat >"$project/preferred.wap" <<'WAP'
canonical words
rule twice $x => $x + $x
WAP
check "apply check lists each line a rule file would change and fails" "$(run_in_project apply check preferred.wap c.wap)" "c.wap:1: fix: use math   # a comment stays
c.wap:2: fix: x = 2 * 3
c.wap:3: fix: print(x + x)
exit 1"
check "apply writes a rule file's rules alone, the comments and layout kept" "$(run_in_project apply preferred.wap c.wap; cat "$project/c.wap")" "exit 0
use math   # a comment stays
x = 2 * 3
print(x + x)"
check "apply check of a file its rules changed finds nothing" "$(run_in_project apply check preferred.wap c.wap)" "exit 0"
check "fix and apply are in the help" "$("$native_wap" help | grep -c -e '^  wap fix ' -e '^  wap apply ' -e '^  wap format rules ')" "5"
mkdir -p "$project/shapes/round"
echo 'area(r: int): int := 3 * r * r' >"$project/shapes/round/circle.wap"
printf 'use "../shapes/round/circle.wap"   # the circle\nprint(area(2))\n' >"$project/shapes/uses_circle.wap"
printf 'canonical uses\n' >"$project/uses.wap"
check "apply of canonical uses names a module used by its path by its dotted name from the top folder, the comment kept" "$(run_in_project apply uses.wap shapes/uses_circle.wap; head -1 "$project/shapes/uses_circle.wap")" "exit 0
use shapes.round.circle   # the circle"
printf 'x  =  2 × 3\n' >"$project/plain.wap"
check "fix without rules writes the canonical words, then the layout" "$(run_in_project fix plain.wap; cat "$project/plain.wap")" "exit 0
x = 2 * 3"
check "a command followed by --help shows its own usage and runs nothing" "$(run_in_project rename --help | grep -c -e '^  wap rename \[--at <file:line:col>\] <word> <new> ' -e '^exit 0$')" "2"
cp "$tree/style.wap" "$project/style.wap"
printf 'f(a: list<int?>): list<text> := []   # kept\n' >"$project/styled.wap"
check "apply of the tree's example style.wap writes list types in brackets, the comment kept" "$(run_in_project apply style.wap styled.wap; cat "$project/styled.wap")" "exit 0
f(a: [int?]): [text] := []   # kept"
printf 'f(a: list<int>): int := 1\n' >"$project/listed.wap"
check "apply without a place writes nothing, lists the changes and says how to write them" "$(cd "$project" && "$native_wap" apply style.wap 2>&1 | grep -c -e '^listed.wap:1: fix: f(a: \[int\]): int := 1$' -e 'name the place: wap apply style.wap \.$'; head -1 "$project/listed.wap")" "2
f(a: list<int>): int := 1"
printf 'f(a: list<int>): int := 1\n' >"$project/aliased.wap"
check "fix rules is apply, said with a got-it note" "$(run_in_project fix rules style.wap aliased.wap; cat "$project/aliased.wap")" "got it: wap fix rules is wap apply
exit 0
f(a: [int]): int := 1"
printf 'x = 2\nif x > 1 { print x }   # small\n' >"$project/flat.wap"
check "apply of style.wap flattens a one-statement if block, the comment kept" "$(run_in_project apply style.wap flat.wap; cat "$project/flat.wap")" "exit 0
x = 2
if x > 1: print x   # small"
printf 'f(a: list<int>):int:=1 // one\n' >"$project/laid.wap"
check "format rules applies the rule file, then lays the whole file out" "$(run_in_project format rules style.wap laid.wap; cat "$project/laid.wap")" "exit 0
f(a: [int]) as int := 1 # one"
printf 'x  =  1 // one\n' >"$project/slashed.wap"
check "fix turns a // comment into a # comment, as the layout does" "$(run_in_project fix slashed.wap; cat "$project/slashed.wap")" "exit 0
x = 1 # one"
mkdir -p "$project/wap/kernel" "$project/wap/core"
echo 'one(): int := 1' >"$project/wap/kernel/units.wap"
printf 'use "../kernel/units.wap"\nprint(one())\n' >"$project/wap/core/counts.wap"
check "apply of canonical uses inside a wap folder names a module of it without wap first" "$(run_in_project apply uses.wap wap/core/counts.wap; head -1 "$project/wap/core/counts.wap")" "exit 0
use kernel.units"
mkdir -p "$project/mixed"
printf 'use "gone.wap"\n' >"$project/mixed/a_refused.wap"
printf 'use "../shapes/round/circle.wap"\nprint(area(1))\n' >"$project/mixed/b_kept.wap"
check "apply says why the compiler refuses a file, still fixes the others and fails" "$(run_in_project apply uses.wap mixed | grep -c -e '^cannot read mixed/gone.wap$' -e '^exit 1$'; head -1 "$project/mixed/b_kept.wap")" "2
use shapes.round.circle"
# a rule asking a type fires where the file is typed: the int's site changes, the float's stays
printf 'rule $x: int * 2 => $x + $x\n' >"$project/typed.wap"
printf 'n = 3\nx = 1.5\nprint(n * 2)   # an int\nprint(x * 2)\n' >"$project/doubled.wap"
check "apply of a typed rule changes a site by its type and leaves a site of another type alone" "$(run_in_project apply typed.wap doubled.wap; cat "$project/doubled.wap")" "exit 0
n = 3
x = 1.5
print(n + n)   # an int
print(x * 2)"
# a typed rule's site inside a definition is that site alone, the definition around it kept
printf 'twice(n: int) as int := n * 2\n' >"$project/body.wap"
check "apply of a typed rule replaces its site inside a definition, not the definition" "$(run_in_project apply typed.wap body.wap; cat "$project/body.wap")" "exit 0
twice(n: int) as int := n + n"
# a typed rule's site written as other code the compiler reads it as, `s == ø` as missing(s), is replaced whole
printf 'rule missing($x: text?) => not $x\n' >"$project/truthy.wap"
printf 'f(s: text?, n: int?) as bool := s == ø or n == ø   # both\n' >"$project/tested.wap"
check "apply of a typed rule replaces the whole site the compiler read it from, a site of another type kept" "$(run_in_project apply truthy.wap tested.wap; cat "$project/tested.wap")" "exit 0
f(s: text?, n: int?) as bool := not s or n == ø   # both"
printf 'x=1+2\n' >"$project/ended.wap"
check "fix writes the canonical layout ending in one line end, no blank line added" "$(run_in_project fix ended.wap; cat "$project/ended.wap"; echo '|')" "exit 0
x = 1 + 2
|"
printf 'class Box { size: int }\nxs = [1, 2]\nprint(xs.length + Box(3).size)\n' >"$project/worded.wap"
check "fix writes a plain word's canonical word where the compiler reads it so, a field of that name kept" "$(run_in_project fix worded.wap; cat "$project/worded.wap")" "exit 0
class Box { size: int }
xs = [1, 2]
print(xs.count + Box(3).size)"
