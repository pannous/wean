#!/usr/bin/env python3
"""Export files of terms nested so deep that a checker which recurses without a limit runs out of stack, for
test/kernel/compare.sh: deep.py <folder> <depth>, one file for each shape."""
import json
import sys
from pathlib import Path

folder, depth = Path(sys.argv[1]), int(sys.argv[2])
PROP, NAT, SUCC, ZERO, BOUND = range(5)   # numbers of the first terms
FIRST = 10


def written(shape, lines):
    names = ["N", "s", "z", "deep", "x", "u", "P", "p", "f"]
    head = [{"meta": {"exporter": {"name": "deep"}}}]
    head += [{"in": i + 1, "str": {"pre": 0, "str": name}} for i, name in enumerate(names)]
    head += [{"il": 1, "succ": 0}, {"ie": PROP, "sort": 1}]
    head += [{"ie": i, "const": {"name": i, "us": []}} for i in (NAT, SUCC, ZERO)]
    head += [{"ie": BOUND, "bvar": 0}, {"ie": 5, "forallE": {"name": 5, "binderInfo": "default", "type": NAT, "body": NAT}}]
    head += [{"axiom": {"name": name, "levelParams": [], "type": type, "isUnsafe": False}} for name, type in ((1, PROP), (2, 5), (3, NAT))]
    with open(folder / f"{shape}-{depth}.ndjson", "w") as out:
        for line in head + lines: out.write(json.dumps(line, separators=(",", ":")) + "\n")


def nested(first, make):
    """the terms around `first`, each made of the one before; and the number of the last"""
    lines, last = [], first
    for i in range(depth):
        lines.append({"ie": FIRST + i, **make(last)})
        last = FIRST + i
    return lines, last


def define(type, value): return {"def": {"name": 4, "levelParams": [], "type": type, "value": value, "hints": "abbrev", "safety": "safe", "all": [4]}}
def binder(kind): return lambda body: {kind: {"name": 5, "binderInfo": "default", "type": NAT, "body": body}}


arguments, last = nested(ZERO, lambda inner: {"app": {"fn": SUCC, "arg": inner}})
written("arguments", arguments + [define(NAT, last)])
spine, last = nested(SUCC, lambda inner: {"app": {"fn": inner, "arg": ZERO}})
written("spine", spine + [define(NAT, last)])
pis, last = nested(NAT, binder("forallE"))
written("pis", pis + [define(PROP, last)])
written("axiom", pis + [{"axiom": {"name": 4, "levelParams": [], "type": last, "isUnsafe": False}}])
lams, last_lam = nested(BOUND, binder("lam"))
shifted = [{k: ({**v, "body": v["body"] + depth} if isinstance(v, dict) and v["body"] >= FIRST else v) if k != "ie" else v + depth for k, v in line.items()} for line in lams]
written("lambdas", pis + shifted + [define(last, last + depth)])
domains, last = nested(NAT, lambda inner: {"forallE": {"name": 5, "binderInfo": "default", "type": inner, "body": NAT}})
written("domains", domains + [{"axiom": {"name": 4, "levelParams": [], "type": last, "isUnsafe": False}}])
lets, last = nested(BOUND, lambda inner: {"letE": {"name": 5, "nondep": False, "type": NAT, "value": ZERO, "body": inner}})
written("lets", lets + [define(NAT, last)])
values, last = nested(ZERO, lambda inner: {"letE": {"name": 5, "nondep": False, "type": NAT, "value": inner, "body": BOUND}})
written("values", values + [define(NAT, last)])
marks, last = nested(ZERO, lambda inner: {"mdata": {"expr": inner, "data": {}}})
written("marks", marks + [define(NAT, last)])
levels = [{"il": i + 2, "succ": i + 1} for i in range(depth)]
sorts = [{"ie": FIRST, "sort": depth}, {"ie": FIRST + 1, "sort": depth + 1}]
written("levels", levels + sorts + [define(FIRST + 1, FIRST)])
names = [{"in": i + 10, "str": {"pre": i + 9 if i else 0, "str": "a"}} for i in range(depth)]
written("names", names + [{"axiom": {"name": depth + 9, "levelParams": [], "type": NAT, "isUnsafe": False}}])
(folder / f"json-{depth}.ndjson").write_text('{"meta":{}}\n' + "[" * depth + "]" * depth + "\n")
# a comparison that goes down on both sides: s (… z) against s (… z') under a definition that differs last
other, last_other = nested(6, lambda inner: {"app": {"fn": SUCC, "arg": inner}})
other = [{"ie": line["ie"] + depth, "app": {"fn": SUCC, "arg": line["app"]["arg"] + (depth if line["app"]["arg"] >= FIRST else 0)}} for line in other]
family = [{"ie": 7, "forallE": {"name": 5, "binderInfo": "default", "type": NAT, "body": PROP}}, {"axiom": {"name": 7, "levelParams": [], "type": 7, "isUnsafe": False}},
          {"def": {"name": 9, "levelParams": [], "type": NAT, "value": ZERO, "hints": "abbrev", "safety": "safe", "all": [4]}}, {"ie": 6, "const": {"name": 9, "us": []}}, {"ie": 8, "const": {"name": 7, "us": []}}]
end = 2 * depth + FIRST
sides = [{"ie": end, "app": {"fn": 8, "arg": FIRST + depth - 1}}, {"ie": end + 1, "app": {"fn": 8, "arg": FIRST + 2 * depth - 1}},
         {"axiom": {"name": 8, "levelParams": [], "type": end, "isUnsafe": False}}, {"ie": end + 2, "const": {"name": 8, "us": []}}, define(end + 1, end + 2)]
written("compared", family + arguments + other + sides)
# walks of the whole term: levels put into a constant's type; and what a comparison of levels goes through
param = [{"il": 2, "param": 6}, {"ie": 6, "sort": 2}]
bodies, last = nested(6, binder("forallE"))
written("instantiated", param + bodies + [{"axiom": {"name": 7, "levelParams": [6], "type": last, "isUnsafe": False}},
        {"ie": FIRST + depth, "const": {"name": 7, "us": [1]}}, define(PROP, FIRST + depth)])
for shape, make in (("maxima-right", lambda i: [2, i + 1]), ("maxima-left", lambda i: [i + 1, 2])):
    chain = [{"il": i + 2, "max": make(i)} for i in range(1, depth)]
    chain += [{"il": depth + 2, "succ": depth + 1}, {"ie": FIRST, "sort": depth + 1}, {"ie": FIRST + 1, "sort": depth + 2}]
    declared = define(FIRST + 1, FIRST)
    declared["def"]["levelParams"] = [6]
    written(shape, [{"il": 2, "param": 6}] + chain + [declared])
