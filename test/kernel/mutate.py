#!/usr/bin/env python3
"""Small export files with one mutation each, cut from a real export, for compare.sh to find where two kernels part.

mutate.py [--source <export.ndjson>] [--seed <n>] [--each <n>]   writes data/mutants anew, the same for the same seed
mutate.py --twins <file> [--source …] [--seed <n>] [--each <n>]   one file of the whole export, every declaration followed by
                                                           mutants of it under names of their own, listed in <file>.tsv
compare.sh --lean data/mutants/*.ndjson | mutate.py --mix        what Lean says of the mutated declarations, by kind
"""

import argparse
import copy
import json
import random
import sys
from collections import Counter, defaultdict
from pathlib import Path

DATA = Path(__file__).resolve().parents[2] / "data"
SOURCE = DATA / "oracle/Init.WF.ndjson"
MUTANTS = DATA / "mutants"
MANIFEST = "manifest.tsv"
SEED = 1
MUTANTS_EACH = 12  # of every kind of mutation
TWINS_EACH = 1  # of every declaration
TWIN_TRIES = 20  # kinds of mutation tried for one twin
TRIES = 400  # declarations tried for one mutant
MAX_LINES = 2500
MAX_DECLARATIONS = 120
VERDICTS = ("accepted", "differs", "refused", "unreadable")

# where a term's tuple holds terms, and which of those places stand under its binder
TERMS_IN = {"app": (1, 2), "lam": (2, 3), "forallE": (2, 3), "letE": (2, 3, 4), "proj": (3,), "mdata": (1,)}
UNDER_BINDER = {("lam", 3), ("forallE", 3), ("letE", 4)}
TERM_FIELDS = {
    "app": ("fn", "arg"),
    "lam": ("name", "type", "body", "binderInfo"),
    "forallE": ("name", "type", "body", "binderInfo"),
    "letE": ("name", "type", "value", "body", "nondep"),
    "proj": ("typeName", "idx", "struct"),
    "const": ("name", "us"),
}
NAME_KEYS = {"name", "induct", "ctor"}
NAME_LIST_KEYS = {"levelParams", "all"}
TERM_KEYS = {"type", "value", "rhs"}
CONSTANTS = ("def", "thm", "opaque", "axiom")
WITH_VALUE = ("def", "thm", "opaque")
LITERAL_NEEDS = {"natVal": ("Nat",), "strVal": ("String.ofList", "Char.ofNat")}
QUOTIENT_NEEDS = ("Eq",)


class Table:
    """Distinct tuples, each once, numbered so that what a tuple is made of comes before it."""

    def __init__(self, first=()):
        self.items, self.numbers = [], {}
        for item in first:
            self.add(item)

    def add(self, item):
        if item not in self.numbers:
            self.numbers[item] = len(self.items)
            self.items.append(item)
        return self.numbers[item]

    def __getitem__(self, number):
        return self.items[number]


names = Table([("anonymous",)])
levels = Table([("zero",)])
terms = Table()


def name_of(text):
    number = 0
    for part in text.split("."):
        number = names.add(("str", number, part))
    return number


def name_text(number):
    parts = []
    while number:
        _, number, part = names[number]
        parts.append(str(part))
    return ".".join(reversed(parts))


def mapped(node, on_name, on_term):
    """A declaration's JSON with every name and term in it replaced."""

    def value_of(key, value):
        if key in NAME_KEYS:
            return on_name(value)
        if key in NAME_LIST_KEYS or (key == "ctors" and value and isinstance(value[0], int)):
            return [on_name(name) for name in value]
        if key in TERM_KEYS:
            return on_term(value)
        if isinstance(value, list):
            return [mapped(item, on_name, on_term) for item in value]
        return value

    return {key: value_of(key, value) for key, value in node.items()}


def read_export(path):
    """The first line, and the declarations as (kind, JSON) over the tables."""
    name_at, level_at, term_at, declarations = {0: 0}, {0: 0}, {}, []
    with open(path, encoding="utf-8") as file:
        head = next(file)
        for line in file:
            data = json.loads(line)
            if "in" in data:
                kind = "str" if "str" in data else "num"
                part = data[kind]
                name_at[data["in"]] = names.add((kind, name_at[part["pre"]], part["str" if kind == "str" else "i"]))
            elif "il" in data:
                number = data.pop("il")
                ((kind, value),) = data.items()
                parts = value if isinstance(value, list) else [value]
                level_at[number] = levels.add((kind, *((name_at if kind == "param" else level_at)[part] for part in parts)))
            elif "ie" in data:
                number = data.pop("ie")
                ((kind, value),) = data.items()
                term_at[number] = terms.add(read_term(kind, value, name_at, level_at, term_at))
            else:
                ((kind, value),) = data.items()
                declarations.append((kind, mapped(value, name_at.__getitem__, term_at.__getitem__)))
    return head, declarations


def read_term(kind, value, name_at, level_at, term_at):
    if kind == "sort":
        return (kind, level_at[value])
    if kind == "const":
        return (kind, name_at[value["name"]], tuple(level_at[level] for level in value["us"]))
    if kind == "mdata":
        return (kind, term_at[value["expr"]])
    if kind not in TERM_FIELDS:
        return (kind, value)
    fields = [value[key] for key in TERM_FIELDS[kind]]
    if kind != "app":
        fields[0] = name_at[fields[0]]
    for place in TERMS_IN[kind]:
        fields[place - 1] = term_at[fields[place - 1]]
    return (kind, *fields)


def reachable(roots):
    """Every term in the given ones, parts first."""
    found, waiting = set(roots), list(roots)
    while waiting:
        term = terms[waiting.pop()]
        for place in TERMS_IN.get(term[0], ()):
            if term[place] not in found:
                found.add(term[place])
                waiting.append(term[place])
    return sorted(found)


def declared(kind, data):
    if kind == "inductive":
        return [item["name"] for part in ("types", "ctors", "recs") for item in data[part]]
    return [data["name"]]


def term_slots(data):
    """The places of a declaration that hold a term, as (JSON object, key)."""
    slots = [(data, key) for key in TERM_KEYS if key in data]
    for value in data.values():
        if isinstance(value, list):
            for item in value:
                if isinstance(item, dict):
                    slots += term_slots(item)
    return sorted(slots, key=lambda slot: (slot[1], slot[0][slot[1]]))


def export_text(head, declarations):
    """The export file of the declarations, numbered anew without gaps."""
    lines = [head.rstrip("\n")]
    name_at, level_at, term_at = {0: 0}, {0: 0}, {}

    def say(value):
        lines.append(json.dumps(value, ensure_ascii=False, separators=(",", ":"), sort_keys=True))

    def put_name(number):
        if number not in name_at:
            kind, before, part = names[number]
            before = put_name(before)
            name_at[number] = len(name_at)
            say({"in": name_at[number], kind: {"pre": before, "str" if kind == "str" else "i": part}})
        return name_at[number]

    def put_level(number):
        if number not in level_at:
            kind, *parts = levels[number]
            parts = [(put_name if kind == "param" else put_level)(part) for part in parts]
            level_at[number] = len(level_at)
            say({"il": level_at[number], kind: parts if kind in ("max", "imax") else parts[0]})
        return level_at[number]

    def put_term(root):
        for number in reachable([root]):
            if number in term_at:
                continue
            kind, *fields = terms[number]
            for place in TERMS_IN.get(kind, ()):
                fields[place - 1] = term_at[fields[place - 1]]
            if kind == "sort":
                value = put_level(fields[0])
            elif kind == "mdata":
                value = {"data": {}, "expr": fields[0]}
            elif kind not in TERM_FIELDS:
                value = fields[0]
            else:
                if kind == "const":
                    fields[1] = [put_level(level) for level in fields[1]]
                if kind != "app":
                    fields[0] = put_name(fields[0])
                value = dict(zip(TERM_FIELDS[kind], fields))
            term_at[number] = len(term_at)
            say({"ie": term_at[number], kind: value})
        return term_at[root]

    for kind, data in declarations:
        # the numbers a declaration needs have their lines before its own
        say({kind: mapped(data, put_name, put_term)})
    return "\n".join(lines) + "\n", len(lines)


class Library:
    """A real export's declarations and what each needs."""

    def __init__(self, path):
        self.head, self.declarations = read_export(path)
        self.place = {name: at for at, each in enumerate(self.declarations) for name in declared(*each)}
        quotient = [at for at, (kind, _) in enumerate(self.declarations) if kind == "quot"]
        self.closure, self.users = [], defaultdict(list)
        for at, (kind, data) in enumerate(self.declarations):
            needed = {self.place[name] for name in self.names_used(kind, data) if name in self.place} - {at}
            if kind == "quot":
                needed |= {other for other in quotient if other < at}
            closure = {at}
            for other in needed:
                self.users[other].append(at)
                if other < at:
                    closure |= self.closure[other]
            if closure & set(quotient):
                closure |= {other for other in quotient if other <= at or kind != "quot"}
            self.closure.append(closure)

    @staticmethod
    def names_used(kind, data):
        used = {name_of(name) for name in QUOTIENT_NEEDS} if kind == "quot" else set()
        for number in reachable([holder[key] for holder, key in term_slots(data)]):
            term = terms[number]
            if term[0] in ("const", "proj"):
                used.add(term[1])
            used |= {name_of(name) for name in LITERAL_NEEDS.get(term[0], ())}
        return used

    def cut(self, chance, at):
        """The declarations that one needs, itself, and one that uses it if that stays small: the list, its place there."""
        wanted = self.closure[at]
        users = [user for user in self.users[at] if len(self.closure[user] | wanted) <= MAX_DECLARATIONS]
        if users:
            wanted = wanted | self.closure[chance.choice(users)]
        places = sorted(wanted)
        return [copy.deepcopy(self.declarations[place]) for place in places], places.index(at)


def constants_of(kind, data):
    return [(item["name"], (kind, item)) for item in ([data] if kind != "inductive" else data["types"] + data["ctors"] + data["recs"])]


class Mutant:
    """The declarations of a file to be, one of them, the site, to be changed."""

    def __init__(self, chance, declarations, site):
        self.chance, self.declarations, self.site = chance, declarations, site

    @property
    def kind(self):
        return self.declarations[self.site][0]

    @property
    def data(self):
        return self.declarations[self.site][1]

    def constants(self):
        """What stands before the site: name -> (kind, JSON) of all but the site's own."""
        return dict(stated for each in self.declarations[: self.site] for stated in constants_of(*each))


# --- terms ---


def lifted(number, by=1, above=0, known=None):
    known = {} if known is None else known
    if (number, above) not in known:
        term = list(terms[number])
        if term[0] == "bvar" and term[1] >= above:
            term[1] += by
        for place in TERMS_IN.get(term[0], ()):
            term[place] = lifted(term[place], by, above + ((term[0], place) in UNDER_BINDER), known)
        known[number, above] = terms.add(tuple(term))
    return known[number, above]


def level_instance(number, values):
    kind, *parts = levels[number]
    if kind == "zero":
        return number
    if kind == "param":
        return values.get(parts[0], number)
    return levels.add((kind, *(level_instance(part, values) for part in parts)))


def term_instance(root, values):
    """The term with its universe parameters replaced."""
    made = {}
    for number in reachable([root]):
        term = list(terms[number])
        if term[0] == "sort":
            term[1] = level_instance(term[1], values)
        elif term[0] == "const":
            term[2] = tuple(level_instance(level, values) for level in term[2])
        for place in TERMS_IN.get(term[0], ()):
            term[place] = made[term[place]]
        made[number] = terms.add(tuple(term))
    return made[root]


def in_a_term(rewrite, *keys):
    """The mutation that rewrites one occurrence in a term of the site, in one of its given fields or in any."""

    def mutate(mutant):
        chance = mutant.chance
        slots = [slot for slot in term_slots(mutant.data) if not keys or slot[1] in keys]
        if not slots:
            return None
        holder, key = chance.choice(slots)
        numbers = reachable([holder[key]])
        above = defaultdict(list)
        for number in numbers:
            for place in TERMS_IN.get(terms[number][0], ()):
                above[terms[number][place]].append((number, place))
        for number in chance.sample(numbers, min(len(numbers), 60)):
            path = []
            at = number
            while at in above:
                at, place = chance.choice(above[at])
                path.append((at, place))
            depth = sum((terms[at][0], place) in UNDER_BINDER for at, place in path)
            new = rewrite(mutant, number, depth)
            if new is None or new == number:
                continue
            for at, place in path:
                term = list(terms[at])
                term[place] = new
                new = terms.add(tuple(term))
            holder[key] = new
            return f"{key} of {name_text(holder.get('name', holder.get('ctor')))}, a {terms[number][0]} {depth} binders deep"
        return None

    return mutate


def swapped_arguments(_, number, depth):
    if terms[number][0] != "app" or terms[terms[number][1]][0] != "app":
        return None
    _, applied, last = terms[number]
    _, function, first = terms[applied]
    return terms.add(("app", terms.add(("app", function, last)), first))


def dropped_argument(_, number, depth):
    return terms[number][1] if terms[number][0] == "app" else None


def doubled_argument(_, number, depth):
    return terms.add(("app", number, terms[number][2])) if terms[number][0] == "app" else None


def with_level(choices):
    def rewrite(mutant, number, depth):
        term = terms[number]
        if term[0] == "sort":
            return terms.add(("sort", mutant.chance.choice(choices(mutant, term[1]))))
        if term[0] == "const" and term[2]:
            at = mutant.chance.randrange(len(term[2]))
            changed = mutant.chance.choice(choices(mutant, term[2][at]))
            return terms.add(("const", term[1], (*term[2][:at], changed, *term[2][at + 1 :])))
        return None

    return rewrite


def other_levels(mutant, level):
    parameters = mutant.data.get("levelParams") or [name for item in mutant.data.get("types", ()) for name in item["levelParams"]]
    found = [0, levels.add(("succ", level)), *(levels.add(("param", name)) for name in parameters)]
    if levels[level][0] == "succ":
        found.append(levels[level][1])
    if levels[level][0] in ("max", "imax"):
        kind, left, right = levels[level]
        found += [left, right, levels.add(("imax" if kind == "max" else "max", left, right))]
    return [other for other in found if other != level] or [levels.add(("succ", level))]


def equal_levels(_, level):
    """The same universe written otherwise; Lean's comparison knows most of these, not all."""
    one = levels.add(("succ", 0))
    found = [
        levels.add(pair)
        for pair in (
            ("max", level, level),
            ("imax", level, level),
            ("max", 0, level),
            ("max", level, 0),
            ("imax", 0, level),
            ("imax", one, level),
        )
    ]
    kind, *parts = levels[level]
    if kind in ("max", "imax"):
        left, right = parts
        found += [levels.add(("max", right, left)), levels.add(("max", left, levels.add((kind, left, right))))]
        found.append(levels.add(("max", levels.add(("imax", left, right)), left)))
    if kind == "succ":
        inner = levels[parts[0]]
        found.append(levels.add(("max", one, level)))
        if inner[0] in ("max", "imax"):
            found.append(levels.add((inner[0], *(levels.add(("succ", part)) for part in inner[1:]))))
    return found


def other_variable(mutant, number, depth):
    if terms[number][0] != "bvar" or depth < 2:
        return None
    return terms.add(("bvar", mutant.chance.choice([other for other in range(depth) if other != terms[number][1]])))


def loose_variable(mutant, number, depth):
    return terms.add(("bvar", depth + mutant.chance.randrange(2))) if terms[number][0] == "bvar" else None


def other_constant(same_type):
    def rewrite(mutant, number, depth):
        if terms[number][0] != "const":
            return None
        known = mutant.constants()
        _, name, given = terms[number]
        if name not in known:
            return None
        type_of = known[name][1]["type"]
        found = [
            other
            for other, (_, data) in known.items()
            if other != name and len(data["levelParams"]) == len(given) and (data["type"] == type_of or not same_type)
        ]
        return terms.add(("const", mutant.chance.choice(found), given)) if found else None

    return rewrite


def binder_part(place, choices):
    def rewrite(mutant, number, depth):
        term = terms[number]
        if term[0] not in ("lam", "forallE"):
            return None
        return terms.add((*term[:place], mutant.chance.choice(choices(term)), *term[place + 1 :]))

    return rewrite


def lambda_for_pi(_, number, depth):
    other = {"lam": "forallE", "forallE": "lam"}.get(terms[number][0])
    return terms.add((other, *terms[number][1:])) if other else None


PROP = terms.add(("sort", 0))
TYPE = terms.add(("sort", levels.add(("succ", 0))))


def around(make, lift=True):
    """The term inside a new binder that it does not use; not lifting it catches the wrong variables."""

    def rewrite(_, number, depth):
        inner = lifted(number)
        if not lift and inner == number:
            return None
        return make(inner if lift else number)

    return rewrite


def beta_redex(inner):
    return terms.add(("app", terms.add(("lam", name_of("wrapped"), TYPE, inner, "default")), PROP))


def let_redex(inner):
    return terms.add(("letE", name_of("wrapped"), TYPE, PROP, inner, False))


def constant_instance(mutant, number, key):
    if terms[number][0] != "const":
        return None
    _, name, given = terms[number]
    _, data = mutant.constants().get(name, (None, {}))
    if key not in data:
        return None
    return term_instance(data[key], dict(zip(data["levelParams"], given)))


def eta_expanded(mutant, number, depth):
    type_of = constant_instance(mutant, number, "type")
    if type_of is None or terms[type_of][0] != "forallE":
        return None
    _, name, domain, _, info = terms[type_of]
    return terms.add(("lam", name, domain, terms.add(("app", number, terms.add(("bvar", 0)))), info))


def unfolded(mutant, number, depth):
    return constant_instance(mutant, number, "value")


def other_field(mutant, number, depth):
    if terms[number][0] != "proj":
        return None
    _, name, index, inner = terms[number]
    return terms.add(("proj", name, index + mutant.chance.choice([-1, 1]) if index else 1, inner))


def other_literal(mutant, number, depth):
    kind, *value = terms[number]
    if kind == "natVal":
        return terms.add((kind, str(int(value[0]) + 1)))
    return terms.add((kind, value[0] + "!")) if kind == "strVal" else None


def written_out(_, number, depth):
    if terms[number][0] != "natVal":
        return None
    value = int(terms[number][1])
    if not value:
        return terms.add(("const", name_of("Nat.zero"), ()))
    return terms.add(("app", terms.add(("const", name_of("Nat.succ"), ())), terms.add(("natVal", str(value - 1)))))


# --- declarations ---


def other_hints(mutant):
    hints = mutant.data["hints"]
    height = hints["regular"] if isinstance(hints, dict) else 0
    choices = ["opaque", "abbrev", {"regular": 0}, {"regular": height + 1}, {"regular": 4000000}]
    mutant.data["hints"] = mutant.chance.choice([other for other in choices if other != hints])
    return f"{hints} to {mutant.data['hints']}"


def as_kind(new, **more):
    """The declaration stated as one of another kind."""

    def mutate(mutant):
        old, data = mutant.declarations[mutant.site]
        if old == new:
            return None
        kept = {key: data[key] for key in ("name", "levelParams", "type")}
        if new != "axiom":
            kept |= {"value": data["value"], "all": data["all"]}
        mutant.declarations[mutant.site] = (new, kept | more)
        return f"{old} to {new}"

    return mutate


def other_value(mutant):
    """Another declaration's value, one of as many universe parameters that stands before."""
    data = mutant.data
    found = [
        (name, other["value"])
        for name, (kind, other) in mutant.constants().items()
        if kind == mutant.kind and other["levelParams"] == data["levelParams"] and other["value"] != data["value"]
    ]
    if not found:
        return None
    name, data["value"] = mutant.chance.choice(found)
    return f"of {name_text(name)}"


def other_parameters(mutant):
    chance = mutant.chance
    holder = chance.choice([data for data in all_objects(mutant.data) if "levelParams" in data])
    given = holder["levelParams"]
    choices = [[*given, name_of("extra")]]
    if given:
        choices += [given[1:], [*given, given[0]]]
    if len(given) > 1:
        choices.append(given[::-1])
    holder["levelParams"] = chance.choice(choices)
    return f"of {name_text(holder['name'])}, {len(given)} to {len(holder['levelParams'])}"


def all_objects(data):
    found = [data]
    for value in data.values():
        if isinstance(value, list):
            for item in value:
                if isinstance(item, dict):
                    found += all_objects(item)
    return found


def in_inductive(part, key, change):
    """The mutation that changes one field of one of an inductive declaration's types, constructors, recursors or rules."""

    def mutate(mutant):
        parts = mutant.data["recs"] if part == "rules" else mutant.data[part]
        holders = [rule for each in parts for rule in each["rules"]] if part == "rules" else parts
        holders = [holder for holder in holders if key in holder]
        if not holders:
            return None
        holder = mutant.chance.choice(holders)
        old = holder[key]
        holder[key] = change(mutant, old)
        return None if holder[key] == old else f"{key} of {name_text(holder.get('name', holder.get('ctor')))}"

    return mutate


def one_off(mutant, count):
    return count + mutant.chance.choice([-1, 1]) if count else 1


def inverted(_, flag):
    return not flag


def reordered(mutant, items):
    return items[1:] + items[:1]


def shortened(mutant, items):
    at = mutant.chance.randrange(len(items)) if items else 0
    return items[:at] + items[at + 1 :]


def repeated(_, items):
    return items + items[:1]


def parameters_everywhere(mutant):
    """The number of parameters changed in every part, as a file made for the other number would have it."""
    by = mutant.chance.choice([-1, 1])
    for item in all_objects(mutant.data):
        if "numParams" in item:
            item["numParams"] += by
            if item["numParams"] < 0:
                return None
            for key in ("numIndices", "numFields"):
                if key in item:
                    item[key] = max(0, item[key] - by)
    return f"by {by}"


def removed_constructor(mutant):
    """A constructor gone from the type, the constructors and the rules; the recursors' types still ask for it."""
    ctors = mutant.data["ctors"]
    if not ctors:
        return None
    gone = mutant.chance.choice(ctors)["name"]
    mutant.data["ctors"] = [ctor for ctor in ctors if ctor["name"] != gone]
    for type_ in mutant.data["types"]:
        type_["ctors"] = [name for name in type_["ctors"] if name != gone]
    for recursor in mutant.data["recs"]:
        recursor["rules"] = [rule for rule in recursor["rules"] if rule["ctor"] != gone]
    return name_text(gone)


def other_rule(mutant):
    """Another rule's right side, of this recursor or of another before it."""
    rules = [rule for item in mutant.data["recs"] for rule in item["rules"]]
    before = [rule for kind, item in mutant.constants().values() if kind == "inductive" for rule in item.get("rules", ())]
    if not rules:
        return None
    rule = mutant.chance.choice(rules)
    others = [other["rhs"] for other in rules + before if other["rhs"] != rule["rhs"]]
    if not others:
        return None
    rule["rhs"] = mutant.chance.choice(others)
    return f"for {name_text(rule['ctor'])}"


def other_sort(mutant):
    """The universe an inductive type lives in changed, in the type itself."""
    chance = mutant.chance
    holder = chance.choice(mutant.data["types"])
    path, at = [], holder["type"]
    while terms[at][0] == "forallE":
        path.append(at)
        at = terms[at][3]
    if terms[at][0] != "sort":
        return None
    level = chance.choice(other_levels(mutant, terms[at][1]) + equal_levels(mutant, terms[at][1]))
    new = terms.add(("sort", level))
    for at in reversed(path):
        new = terms.add((*terms[at][:3], new, terms[at][4]))
    holder["type"] = new
    return f"of {name_text(holder['name'])}"


def without_recursors(mutant):
    mutant.data["recs"] = []
    return "all"


def unsafe(mutant):
    for item in all_objects(mutant.data):
        if "isUnsafe" in item:
            item["isUnsafe"] = True
    if "safety" in mutant.data:
        mutant.data["safety"] = mutant.chance.choice(["unsafe", "partial"])
    return "stated"


def taken_name(mutant):
    mutant.data["name"] = mutant.chance.choice(sorted(mutant.constants()) or [mutant.data["name"]])
    return name_text(mutant.data["name"])


def moved_last(mutant):
    moved = mutant.declarations.pop(mutant.site)
    mutant.declarations.append(moved)
    changed = mutant.site != len(mutant.declarations) - 1
    mutant.site = len(mutant.declarations) - 1
    return "after what uses it" if changed else None


def left_out(mutant):
    if mutant.site == len(mutant.declarations) - 1:
        return None
    mutant.declarations.pop(mutant.site)
    return "what uses it stays"


ANY = (*CONSTANTS, "inductive")
MUTATIONS = {
    "swapped-arguments": (ANY, in_a_term(swapped_arguments)),
    "dropped-argument": (ANY, in_a_term(dropped_argument)),
    "doubled-argument": (ANY, in_a_term(doubled_argument)),
    "other-level": (ANY, in_a_term(with_level(other_levels))),
    "equal-level": (ANY, in_a_term(with_level(equal_levels))),
    "other-variable": (ANY, in_a_term(other_variable)),
    "loose-variable": (ANY, in_a_term(loose_variable)),
    "other-constant": (ANY, in_a_term(other_constant(same_type=False))),
    "same-type-constant": (ANY, in_a_term(other_constant(same_type=True))),
    "binder-info": (ANY, in_a_term(binder_part(4, lambda term: ["default", "implicit", "instImplicit", "strictImplicit"]))),
    "binder-name": (ANY, in_a_term(binder_part(1, lambda term: [name_of("renamed")]))),
    "binder-type": (ANY, in_a_term(binder_part(2, lambda term: [PROP, TYPE]))),
    "lambda-for-pi": (ANY, in_a_term(lambda_for_pi)),
    "beta-redex": (ANY, in_a_term(around(beta_redex))),
    "let-redex": (ANY, in_a_term(around(let_redex))),
    "beta-capture": (ANY, in_a_term(around(beta_redex, lift=False))),
    "let-capture": (ANY, in_a_term(around(let_redex, lift=False))),
    "eta-expanded": (ANY, in_a_term(eta_expanded)),
    "unfolded": (ANY, in_a_term(unfolded)),
    "constructor-unfolded": (("inductive",), in_a_term(unfolded, "type")),
    "other-field": (ANY, in_a_term(other_field)),
    "other-literal": (ANY, in_a_term(other_literal)),
    "literal-written-out": (ANY, in_a_term(written_out)),
    "other-hints": (("def",), other_hints),
    "def-as-theorem": (("def",), as_kind("thm")),
    "def-as-opaque": (("def",), as_kind("opaque", isUnsafe=False)),
    "def-as-axiom": (("def",), as_kind("axiom", isUnsafe=False)),
    "theorem-as-def": (("thm",), as_kind("def", hints="opaque", safety="safe")),
    "opaque-as-def": (("opaque",), as_kind("def", hints={"regular": 1}, safety="safe")),
    "other-proof": (("thm",), other_value),
    "other-value": (("def",), other_value),
    "other-parameters": (ANY, other_parameters),
    "taken-name": (CONSTANTS, taken_name),
    "unsafe": (ANY, unsafe),
    "moved-last": (ANY, moved_last),
    "left-out": (ANY, left_out),
    "parameter-count": (("inductive",), in_inductive("types", "numParams", one_off)),
    "parameters-everywhere": (("inductive",), parameters_everywhere),
    "index-count": (("inductive",), in_inductive("types", "numIndices", one_off)),
    "nested-count": (("inductive",), in_inductive("types", "numNested", one_off)),
    "recursive-flag": (("inductive",), in_inductive("types", "isRec", inverted)),
    "reflexive-flag": (("inductive",), in_inductive("types", "isReflexive", inverted)),
    "field-count": (("inductive",), in_inductive("ctors", "numFields", one_off)),
    "constructor-parameters": (("inductive",), in_inductive("ctors", "numParams", one_off)),
    "constructor-number": (("inductive",), in_inductive("ctors", "cidx", one_off)),
    "constructors-reordered": (("inductive",), in_inductive("types", "ctors", reordered)),
    "constructor-repeated": (("inductive",), in_inductive("types", "ctors", repeated)),
    "constructor-removed": (("inductive",), removed_constructor),
    "inductive-sort": (("inductive",), other_sort),
    "k-flag": (("inductive",), in_inductive("recs", "k", inverted)),
    "motive-count": (("inductive",), in_inductive("recs", "numMotives", one_off)),
    "minor-count": (("inductive",), in_inductive("recs", "numMinors", one_off)),
    "recursor-parameters": (("inductive",), in_inductive("recs", "numParams", one_off)),
    "rules-reordered": (("inductive",), in_inductive("recs", "rules", reordered)),
    "rule-removed": (("inductive",), in_inductive("recs", "rules", shortened)),
    "rule-fields": (("inductive",), in_inductive("rules", "nfields", one_off)),
    "other-rule": (("inductive",), other_rule),
    "rule-variable": (("inductive",), in_a_term(other_variable, "rhs")),
    "without-recursors": (("inductive",), without_recursors),
}


# what changes the other declarations or their order, so it says nothing about a twin
ON_FILES = ("taken-name", "moved-last", "left-out")


def made(library, mutation, chance, seen):
    """One mutant of a kind: its text, the mutated declaration's place and name, what was done; None if none is found."""
    kinds, mutate = MUTATIONS[mutation]
    places = [at for at, (kind, _) in enumerate(library.declarations) if kind in kinds and len(library.closure[at]) <= MAX_DECLARATIONS]
    for _ in range(TRIES if places else 0):
        at = chance.choice(places)
        declarations, site = library.cut(chance, at)
        mutant = Mutant(chance, declarations, site)
        name = name_text(declared(*declarations[site])[0])
        done = mutate(mutant)
        if done is None:
            continue
        text, lines = export_text(library.head, mutant.declarations)
        if lines <= MAX_LINES and text not in seen:
            seen.add(text)
            return text, mutant.site, name, done
    return None


def generate(source, seed, each):
    library = Library(source)
    MUTANTS.mkdir(parents=True, exist_ok=True)
    for old in MUTANTS.glob("*-*.ndjson"):
        old.unlink()
    rows, seen = [], set()
    for mutation in MUTATIONS:
        for count in range(1, each + 1):
            found = made(library, mutation, random.Random(f"{seed} {mutation} {count}"), seen)
            if not found:
                print(f"{mutation}: only {count - 1}", file=sys.stderr)
                break
            text, site, name, done = found
            file = f"{mutation}-{count:02}.ndjson"
            (MUTANTS / file).write_text(text, encoding="utf-8")
            rows.append(f"{file}\t{mutation}\t{site}\t{name}\t{done}\n")
    (MUTANTS / MANIFEST).write_text("".join(rows), encoding="utf-8")
    print(f"{len(rows)} mutants of {len(MUTATIONS)} kinds in {MUTANTS}")


class Twin(Mutant):
    """A declaration alone, under names of its own, to be changed; `known` is what stands before it, as constants() gives it."""

    def __init__(self, chance, declaration, prefix, known):
        kind, data = declaration
        own = {name: prefixed(name, prefix) for name in declared(kind, data)}
        renamed = mapped(data, lambda name: own.get(name, name), lambda term: term_renamed(term, own))
        super().__init__(chance, [(kind, renamed)], 0)
        self.known = known

    def constants(self):
        return self.known


def prefixed(number, prefix):
    if not number:
        return name_of(prefix)
    kind, before, part = names[number]
    return names.add((kind, prefixed(before, prefix), part))


def term_renamed(root, own):
    made = {}
    for number in reachable([root]):
        term = list(terms[number])
        if term[0] in ("const", "proj"):
            term[1] = own.get(term[1], term[1])
        for place in TERMS_IN.get(term[0], ()):
            term[place] = made[term[place]]
        made[number] = terms.add(tuple(term))
    return made[root]


def twin_of(declaration, chance, prefix, known):
    """The twin's declaration and what was done to it; None if nothing could be."""
    fitting = [mutation for mutation, (kinds, _) in MUTATIONS.items() if declaration[0] in kinds and mutation not in ON_FILES]
    for mutation in chance.choices(fitting, k=TWIN_TRIES if fitting else 0):
        twin = Twin(chance, declaration, prefix, known)
        if done := MUTATIONS[mutation][1](twin):
            return twin.declarations[0], mutation, done
    return None


def generate_twins(source, seed, each, file):
    head, declarations = read_export(source)
    known, everything, rows = {}, [], []
    for declaration in declarations:
        everything.append(declaration)
        for count in range(1, each + 1):
            name = name_text(declared(*declaration)[0])
            if made := twin_of(declaration, random.Random(f"{seed} {name} {count}"), f"mutant{count}", known):
                twin, mutation, done = made
                everything.append(twin)
                rows.append(f"{name_text(declared(*twin)[0])}\t{mutation}\t{done}\n")
        known.update(constants_of(*declaration))
    file.write_text(export_text(head, everything)[0], encoding="utf-8")
    file.with_suffix(".tsv").write_text("".join(rows), encoding="utf-8")
    print(f"{len(rows)} mutants beside {len(declarations)} declarations in {file}")


def mix():
    verdicts = defaultdict(list)
    for line in sys.stdin:
        file, verdict = line.rstrip("\n").split("\t", 1)
        verdicts[Path(file).name].append(verdict.split(" ")[0].rstrip(":"))
    counts = defaultdict(Counter)
    for row in (MUTANTS / MANIFEST).read_text(encoding="utf-8").splitlines():
        file, mutation, site, *_ = row.split("\t")
        if said := verdicts[file]:
            counts[mutation][said[min(int(site), len(said) - 1)]] += 1
    counts["ALL"] = sum(counts.values(), Counter())
    print(f"{'':24}" + "".join(f"{verdict:>11}" for verdict in VERDICTS))
    for mutation, count in counts.items():
        print(f"{mutation:24}" + "".join(f"{count[verdict] or '':>11}" for verdict in VERDICTS))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--source", type=Path, default=SOURCE)
    parser.add_argument("--seed", type=int, default=SEED)
    parser.add_argument("--each", type=int)
    parser.add_argument("--twins", type=Path)
    parser.add_argument("--mix", action="store_true")
    arguments = parser.parse_args()
    if arguments.mix:
        mix()
    elif arguments.twins:
        generate_twins(arguments.source, arguments.seed, arguments.each or TWINS_EACH, arguments.twins)
    else:
        generate(arguments.source, arguments.seed, arguments.each or MUTANTS_EACH)


if __name__ == "__main__":
    main()
