#!/usr/bin/env bash
# A command whose effect on scopes and grammar the parser applies itself is refused aloud once a program of the file
# elaborates it, for what the program does is not known; Lean's own effect is never read on by. What no such program
# touches is read as Lean reads it. Run it with bash test/parser/test_replaced.sh
source "$(dirname "$0")/../native/checks.sh"
source "$(dirname "$0")/../beside_lean.sh"
CASES=$HERE/replaced
# the last line of wean's answer
answered() { (cd "$TREE" && "$SEED" parser/main.wap "$CASES/$1.lean" 2>/dev/null | tail -n 1); }
refused() { # <what> <case> <place> <the command's kind>
	check "$1" "$(answered "$2")" "error $3: what the program for $4 does to scopes and grammar is not known"
}
BUILTIN=Lean.Parser.Command
refused "by @[command_elab]" open 6:0 $BUILTIN.open
refused "by a local one" end 5:0 $BUILTIN.end
refused "by attribute [command_elab]" attribute 5:0 $BUILTIN.open
refused "by elab_rules" rules 5:0 $BUILTIN.namespace
refused "by elab_rules (kind := …)" rules_by_kind 4:0 $BUILTIN.section
refused "by @[macro]" macro_program 4:0 $BUILTIN.open
refused "by macro_rules (kind := …) for whatever tree" macro_by_kind 4:0 $BUILTIN.open
refused "Lean's own command that holds one" holder 4:0 Lean.guardMsgsCmd
refused "a command of the file that holds one, through another, whatever namespace it is in" nested 7:0 'Lean.commandQuiet!_'
refused "a command of the file that holds an open … in one" before_in 4:0 'commandQuiet!_'
check "what changes neither scopes nor grammar, and a macro that wean evaluates, are read as by Lean" \
	"$(bash "$HERE/compare.sh" "$CASES"/{harmless,own_macro}.lean | tail -n 1 | cut -d, -f1)" "alike: 2 of 2 files whole"
exit $((failures > 0))
