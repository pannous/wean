#!/usr/bin/env python3
"""probes/backend/profile.py <guest-profile.json> [<count>]: the functions a WebAssembly program spends its time in,
by themselves and with what they call; made by wasmtime run --profile=guest,<file>,1ms."""
import json, sys
from collections import Counter

profile = json.load(open(sys.argv[1]))
count = int(sys.argv[2]) if len(sys.argv) > 2 else 25
thread = profile["threads"][0]
texts = thread.get("stringArray") or profile["shared"]["stringArray"]
frames, functions, stacks = thread["frameTable"], thread["funcTable"], thread["stackTable"]


def name(stack):
    return texts[functions["name"][frames["func"][stacks["frame"][stack]]]]


alone, within = Counter(), Counter()
samples = [stack for stack in thread["samples"]["stack"] if stack is not None]
for stack in samples:
    alone[name(stack)] += 1
    seen = set()
    while stack is not None:
        seen.add(name(stack))
        stack = stacks["prefix"][stack]
    within.update(seen)
for title, counter in (("alone", alone), ("with what they call", within)):
    print(f"-- {title}, {len(samples)} samples")
    for function, hits in counter.most_common(count):
        print(f"{100 * hits / len(samples):5.1f} %  {function}")
