#!/usr/bin/env bash
tree=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
source "$tree/test/wap/compile.sh"
probe() { check "$1" "$(ran "$1" "$2")" "$3"; }
probe nested_predicates 'positive(n: int): bool := n > 0
type Positive = int where positive(it)
bounded(n: int): bool := if positive(n) then n < 10 else no
type Bounded = Positive where bounded(it)
choose(n: int): int := if bounded(n) then n + 1 else 0
print choose(3)
print choose(-2)' '4
0'
probe conditional_overloads 'positive(n: int): bool := n > 0
bounded(n: int): bool := if positive(n) then n < 10 else no
pick(n: int where bounded(it)): text := "bounded"
pick(n: int): text := "plain"
print pick(3)
print pick(12)
print pick(-2)' 'bounded
plain
plain'
probe nested_narrowing 'positive(n: int): bool := n > 0
type Positive = int where positive(it)
kept(n: Positive): int := n
inner(n: int): int := if positive(n) then kept(n) else 0
outer(n: int): int := if inner(n) > 0 then inner(n) + 1 else 0
print outer(4)
print outer(-1)' '5
0'
exit $((failures > 0))
