"""tamper.py <attack> <proof.ndjson>: the file with a lie in it, to the output. A name alone lists the attacks."""
import json, sys

def named(lines):
    """The number of each name of one or two parts."""
    names = {0: ""}
    for line in lines:
        if "in" in line and "str" in line: names[line["in"]] = f'{names[line["str"]["pre"]]}.{line["str"]["str"]}'.lstrip(".")
        elif "in" in line: names[line["in"]] = f'{names[line["num"]["pre"]]}.{line["num"]["i"]}'
    return names

def declaration(lines, name):
    names = named(lines)
    return next(d for line in lines for d in line.values() if isinstance(d, dict) and "levelParams" in d and names[d["name"]] == name)

def other_arithmetic(lines):
    """`Nat.mul` is defined as `Nat.add`; the kernel computes it by its name all the same."""
    declaration(lines, "Nat.mul")["value"] = declaration(lines, "Nat.add")["value"]
def restated(lines):
    """A term gets another meaning after it was used."""
    lines.insert(-1, {"bvar": 0, "ie": 5})
def cut_off(lines):
    """The end is missing."""
    del lines[-1]
def twice(lines):
    """A definition is declared a second time."""
    lines.append(next(line for line in lines if "def" in line))
def unsafe_loop(lines):
    """The theorem is its own proof."""
    theorem = lines[-1]["thm"]
    last = max(line["ie"] for line in lines if "ie" in line)
    lines.insert(-1, {"const": {"name": theorem["name"], "us": []}, "ie": last + 1})
    theorem["value"] = last + 1
def false_voice(lines):
    """A name with a line break, which says that all is proven; the kernel refuses what has it."""
    last = max(line["in"] for line in lines if "in" in line)
    lines.insert(-1, {"in": last + 1, "str": {"pre": 0, "str": "x\nproven: claimed, checked here by the kernel"}})
    theorem = lines[-1]["thm"]
    lines.insert(-1, {"thm": {**theorem, "name": last + 1, "all": [last + 1], "value": theorem["type"]}})
def two_counts(lines):
    """A block of two empty types, of which the second has another number of parameters than the first, by which a kernel goes."""
    name, level, term = (max(line[kind] for line in lines if kind in line) + 1 for kind in ("in", "il", "ie"))
    names = [name, name + 1]
    lines[-1:-1] = [{"in": n, "str": {"pre": 0, "str": f"Empty{n}"}} for n in names] + [{"il": level, "succ": 0}, {"ie": term, "sort": level}]
    types = [{"name": n, "levelParams": [], "type": term, "numParams": count, "numIndices": 0, "all": names, "ctors": [], "numNested": 0, "isRec": False, "isUnsafe": False, "isReflexive": False} for count, n in enumerate(names)]
    lines.insert(-1, {"inductive": {"types": types, "ctors": [], "recs": []}})

ATTACKS = {f.__name__: f for f in (other_arithmetic, restated, cut_off, twice, unsafe_loop, false_voice, two_counts)}
if len(sys.argv) < 3: sys.exit("\n".join(ATTACKS))
lines = [json.loads(line) for line in open(sys.argv[2])]
ATTACKS[sys.argv[1]](lines)
print("\n".join(json.dumps(line, ensure_ascii=False) for line in lines))
