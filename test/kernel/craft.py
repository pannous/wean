#!/usr/bin/env python3
"""Crafted inductive declarations, one export file each in data/crafted, for test/kernel/compare.sh: containers,
universes, positivity, parameters; then random universe levels and definitions held together by one rule each. Each file also states the recursors wean makes, so Lean compares them with its own."""

import ast
import json
import math
import random
import shutil
import subprocess
from pathlib import Path

HERE = Path(__file__).resolve().parent
TREE = HERE.parents[1]
OUT = TREE / "data/crafted"
WAP = TREE / "data/seed/wap"


# --- terms and levels as tuples
def V(i): return ("bvar", i)
def S(level=0): return ("sort", level)
def C(name, *levels): return ("const", name, levels)
def A(f, *items):
    for item in items: f = ("app", f, item)
    return f
def Pi(*parts):
    *domains, body = parts
    for domain in reversed(domains): body = ("forallE", domain, body)
    return body
def Lam(domain, body): return ("lam", domain, body)
def Let(type, value, body): return ("letE", type, value, body)
def Num(value): return ("natVal", value)
def Str(value): return ("strVal", value)
def Proj(name, i, of): return ("proj", name, i, of)
def Marked(of): return ("mdata", of)
def succ(l): return ("succ", l)
def mx(a, b): return ("max", a, b)
def imx(a, b): return ("imax", a, b)
Prop, Type = S(0), S(succ(0))


class File:
    def __init__(self):
        self.lines, self.tables = [{"meta": {"exporter": {"name": "craft"}}}], {"in": {(): 0}, "il": {0: 0}, "ie": {}}

    def number(self, table, key, stated):
        if key not in self.tables[table]:
            made = stated()
            self.tables[table][key] = len(self.tables[table])
            self.lines.append({table: self.tables[table][key], **made})
        return self.tables[table][key]

    def name(self, name):
        parts = tuple(name.split(".")) if isinstance(name, str) else name
        def stated():
            pre, last = self.name(parts[:-1]), parts[-1]
            return {"num": {"pre": pre, "i": last}} if isinstance(last, int) else {"str": {"pre": pre, "str": last}}
        return self.number("in", parts, stated)

    def level(self, level):
        def stated():
            if isinstance(level, str): return {"param": self.name(level)}
            kind, *sides = level
            return {kind: self.level(sides[0]) if kind == "succ" else [self.level(side) for side in sides]}
        return self.number("il", level, stated)

    def term(self, term):
        def stated():
            kind, *of = term
            if kind == "natVal": return {kind: str(of[0])}
            if kind == "strVal": return {kind: of[0]}
            if kind == "bvar": return {kind: of[0]}
            if kind == "sort": return {kind: self.level(of[0])}
            if kind == "const": return {kind: {"name": self.name(of[0]), "us": [self.level(l) for l in of[1]]}}
            if kind == "app": return {kind: {"fn": self.term(of[0]), "arg": self.term(of[1])}}
            if kind in ("lam", "forallE"):
                return {kind: {"name": self.name("x"), "binderInfo": "default", "type": self.term(of[0]), "body": self.term(of[1])}}
            if kind == "mdata": return {kind: {"expr": self.term(of[0]), "data": {}}}
            if kind == "letE":
                return {kind: {"name": self.name("x"), "nondep": False, "type": self.term(of[0]), "value": self.term(of[1]), "body": self.term(of[2])}}
            return {kind: {"typeName": self.name(of[0]), "idx": of[1], "struct": self.term(of[2])}}
        return self.number("ie", term, stated)

    def head(self, name, levels, type):
        return {"name": self.name(name), "levelParams": [self.name(l) for l in levels], "type": self.term(type)}

    def axiom(self, name, type, levels=()):
        self.lines.append({"axiom": {**self.head(name, levels, type), "isUnsafe": False}})

    def theorem(self, name, type, value, levels=()):
        self.lines.append({"thm": {**self.head(name, levels, type), "value": self.term(value), "all": [self.name(name)]}})

    def definition(self, name, type, value, levels=(), safety="safe"):
        self.lines.append({"def": {**self.head(name, levels, type), "value": self.term(value), "hints": "abbrev", "safety": safety, "all": [self.name(name)]}})

    def inductive(self, params, *types, levels=(), unsafe=False):
        """types: (name, type, [(constructor, type)…])"""
        everything = [self.name(name) for name, _, _ in types]
        stated, ctors = [], []
        for name, type, constructors in types:
            stated.append({**self.head(name, levels, type), "numParams": params, "all": everything, "isUnsafe": unsafe,
                           "ctors": [self.name(constructor) for constructor, _ in constructors]})
            ctors += [{**self.head(constructor, levels, of), "induct": self.name(name)} for constructor, of in constructors]
        self.lines.append({"inductive": {"types": stated, "ctors": ctors, "recs": []}})

    def state_recursors(self, printed):
        """the recursors and flags wean made, stated beside each declaration it accepted"""
        by_types = {tuple(line["inductive"]["types"][0]["all"]): line["inductive"] for line in self.lines if "inductive" in line and line["inductive"]["types"]}
        declaring = {"inductive", "def", "axiom", "thm"}
        declarations = [line for line in self.lines if declaring & line.keys()]
        self.lines = [line for line in self.lines if not declaring & line.keys()]
        for text in printed:
            name, levels, type, everything, params, indices, motives, minors, k, rules, nested, recursive, reflexive = ast.literal_eval(text)
            everything = [self.name(part) for part in everything]
            of = by_types[tuple(everything)]
            of["recs"].append({**self.head(name, levels, type), "all": everything, "numParams": params, "numIndices": indices, "numMotives": motives,
                               "numMinors": minors, "k": bool(k), "isUnsafe": of["types"][0]["isUnsafe"],
                               "rules": [{"ctor": self.name(ctor), "nfields": fields, "rhs": self.term(value)} for ctor, fields, value in rules]})
            for stated in of["types"]: stated.update({"numNested": nested, "isRec": bool(recursive), "isReflexive": bool(reflexive)})
        self.lines += declarations

    def write(self, name):
        (OUT / f"{name}.ndjson").write_text("".join(json.dumps(line, ensure_ascii=False) + "\n" for line in self.lines))


u, v = "u", "v"
def basics(f):
    f.inductive(0, ("Unit", Type, [("Unit.unit", C("Unit"))]))
    f.inductive(0, ("False", Prop, []))
    f.inductive(0, ("Nat", Type, [("Nat.zero", C("Nat")), ("Nat.succ", Pi(C("Nat"), C("Nat")))]))
    f.inductive(1, ("List", Pi(S(succ(u)), S(succ(u))), [
        ("List.nil", Pi(S(succ(u)), A(C("List", u), V(0)))),
        ("List.cons", Pi(S(succ(u)), V(0), A(C("List", u), V(1)), A(C("List", u), V(2))))]), levels=[u])
    f.inductive(1, ("Neg", Pi(Type, Type), [("Neg.mk", Pi(Type, Pi(V(0), C("Nat")), A(C("Neg"), V(1))))]))
    f.inductive(1, ("Fun", Pi(Type, Type), [("Fun.mk", Pi(Type, Pi(C("Nat"), V(1)), A(C("Fun"), V(1))))]))
    f.inductive(1, ("Phantom", Pi(Type, Type), [("Phantom.mk", Pi(Type, A(C("Phantom"), V(0))))]))
    f.inductive(1, ("Vec", Pi(Type, C("Nat"), Type), [
        ("Vec.nil", Pi(Type, A(C("Vec"), V(0), C("Nat.zero")))),
        ("Vec.cons", Pi(Type, C("Nat"), V(1), A(C("Vec"), V(2), V(1)), A(C("Vec"), V(3), A(C("Nat.succ"), V(2)))))]))
    f.inductive(1, ("Eq", Pi(S(u), V(0), V(1), Prop), [("Eq.refl", Pi(S(u), V(0), A(C("Eq", u), V(1), V(0), V(0))))]), levels=[u])
    f.inductive(1, ("Odd1", Pi(Type, Type), [("odd1", Pi(Type, V(0), A(C("Odd1"), V(1))))]))
    f.inductive(1, ("Ma", Pi(Type, Type), [("Ma.mk", Pi(Type, V(0), A(C("Mb"), V(1)), A(C("Ma"), V(2))))]),
                   ("Mb", Pi(Type, Type), [("Mb.nil", Pi(Type, A(C("Mb"), V(0)))), ("Mb.mk", Pi(Type, A(C("Ma"), V(0)), A(C("Mb"), V(1))))]))
    f.inductive(1, ("Wrap", Pi(Prop, Prop), [("Wrap.mk", Pi(Prop, V(0), A(C("Wrap"), V(1))))]))
    f.inductive(1, ("PropBox", Pi(Type, Prop), [("PropBox.mk", Pi(Type, V(0), A(C("PropBox"), V(1))))]))
    f.definition("Id", Pi(Type, Type), Lam(Type, V(0)))
    f.definition("Const", Pi(Type, Type), Lam(Type, C("Unit")))
    f.definition("L", Pi(Type, Type), Lam(Type, A(C("List", 0), V(0))))
    f.definition("Family", S(succ(succ(0))), Pi(C("Nat"), Type))
    f.definition("optParam", Pi(S(u), V(0), S(u)), Lam(S(u), Lam(V(0), V(1))), levels=[u])
    f.definition("outParam", Pi(S(u), S(u)), Lam(S(u), V(0)), levels=[u])
    f.definition("autoParam", Pi(S(u), C("Nat"), S(u)), Lam(S(u), Lam(C("Nat"), V(1))), levels=[u])


T = C("T")
Nat = C("Nat")
LT = A(C("List", 0), T)
cases = {}
def case(make): cases[make.__name__] = make; return make
def simple(name, *fields, type=Type, result=None, params=0, unsafe=False, levels=()):
    """a type T of one constructor with these fields"""
    cases[name] = lambda f: f.inductive(params, ("T", type, [("T.mk", Pi(*fields, result or C("T", *levels)))]), unsafe=unsafe, levels=levels)

simple("plain")
simple("recursive", T)
simple("negative", Pi(T, Nat))
simple("negative_unsafe", Pi(T, Nat), unsafe=True)
simple("negative_hidden", A(C("Id"), Pi(T, Nat)))
simple("negative_twice", Pi(Pi(T, Nat), Nat))
simple("negative_erased", Pi(A(C("Const"), T), Nat))
simple("reflexive", Pi(Nat, T))
simple("reflexive_twice", Pi(Nat, Nat, T))
simple("unfolds_to_itself", A(C("Id"), T))
simple("function_unfolds", A(C("Id"), Pi(Nat, A(C("Id"), T))))
simple("erased", A(C("Const"), T))
simple("result_unfolds", result=A(C("Id"), T))
simple("result_other", result=Nat)
simple("result_beta", result=A(Lam(Type, V(0)), T))
simple("result_let", result=Let(Type, Nat, T))
simple("result_type", result=Type)
simple("constructor_let", Nat, result=Let(Nat, V(0), T))
simple("field_let", Let(Type, Nat, V(0)))
simple("field_let_itself", Let(Type, T, V(0)))
simple("field_value", C("Nat.zero"))
simple("field_loose", V(3))
simple("field_loose_itself", A(C("List", 0), A(Lam(Nat, T), V(3))))
simple("field_unknown", C("Unknown"))
simple("nested", LT)
simple("nested_twice", A(C("List", 0), LT), LT)
simple("nested_same_twice", LT, LT)
simple("nested_function", Pi(Nat, LT))
simple("nested_negative", A(C("Neg"), T))
simple("nested_negative_unsafe", A(C("Neg"), T), unsafe=True)
simple("nested_left", Pi(LT, Nat))
simple("nested_fun", A(C("Fun"), T))
simple("nested_fun_of_list", A(C("Fun"), LT))
simple("nested_phantom", A(C("Phantom"), T))
simple("nested_phantom_erased", A(C("Phantom"), A(C("Const"), T)))
simple("nested_phantom_ill_typed", A(C("Phantom"), A(C("Id"), A(C("Nat.succ"), T))))
simple("nested_phantom_negative", A(C("Phantom"), Pi(T, Nat)))
simple("nested_indexed", A(C("Vec"), T, C("Nat.zero")))
simple("nested_indexed_by_field", Nat, A(C("Vec"), T, V(0)))
simple("nested_local", Nat, A(C("List", 0), Pi(A(C("Eq", succ(0)), Nat, V(0), V(0)), T)))
simple("nested_local_binder", Pi(Type, A(C("Fun"), Pi(V(0), T))))
simple("nested_level_count", A(C("List"), T))
simple("nested_level_count_more", A(C("List", 0, 0), T))
simple("nested_level_wrong", A(C("List", succ(0)), T))
simple("nested_level_max", A(C("List", mx(0, 0)), T))
simple("nested_levels_two_ways", A(C("List", mx(0, 0)), T), LT)
simple("nested_overapplied", A(C("List", 0), T, Nat))
simple("nested_unfolds", A(C("L"), T))
simple("nested_unfolds_unsafe", A(C("L"), T), unsafe=True)
simple("nested_odd_constructor_name", A(C("Odd1"), T))
simple("nested_mutual", A(C("Ma"), T))
simple("nested_mutual_second", A(C("Mb"), T), A(C("Ma"), T))
simple("nested_equality", A(C("Eq", succ(0)), T, V(0), V(0)))
simple("nested_equality_of_fields", T, T, A(C("Eq", succ(0)), T, V(0), V(1)))
simple("nested_equality_of_types", A(C("Eq", succ(succ(0))), Type, T, T))
simple("nested_equality_of_values", A(C("Eq", succ(0)), T, C("T.mk"), C("T.mk")))
simple("nested_in_prop", A(C("Wrap"), T), type=Prop)
simple("nested_prop_box", A(C("PropBox"), T))
simple("prop_nested_list", A(C("List", 0), A(C("PropBox"), T)))
simple("nested_applied_type", A(C("List", 0), A(T, Nat)))
simple("nested_projection", A(C("List", 0), Proj("T", 0, C("Unit.unit"))))
simple("projection_of_auxiliary", A(C("List", 0), T), A(C("Eq", succ(0)), Nat, Proj("_nested.List_1", 0, V(0)), C("Nat.zero")))
simple("names_auxiliary", LT, C("_nested.List_1"))
simple("names_auxiliary_wrong", LT, C("_nested.foo.bar"))
simple("type_names_auxiliary", type=A(Lam(S(succ(succ(0))), Type), C("_nested.X")))
simple("proposition", type=Prop)
simple("proposition_with_field", Nat, type=Prop)
simple("proposition_recursive", T, type=Prop)
simple("proposition_with_large_field", Type, type=Prop)
simple("proof_field", C("False"), type=Prop)
simple("proof_field_unfolded", A(Lam(Type, C("False")), Nat), type=Prop)
simple("sort_u", type=S(u), levels=[u])
simple("sort_u_with_nat", Nat, type=S(u), levels=[u])
simple("sort_u_level_named_twice", type=S(u), levels=[u, u])
simple("sort_u_recursive", C("T", u), type=S(u), levels=[u])
simple("sort_u_with_proof", C("False"), type=S(u), levels=[u])
simple("sort_u_nested", A(C("List", u), C("T", u)), type=S(succ(u)), levels=[u])
simple("sort_u_nested_named_u", A(C("List", v), C("T", v)), type=S(succ(v)), levels=[v])
simple("sort_u_nested_level_wrong", A(C("List", u), C("T", u)), type=S(succ(mx(u, succ(0)))), levels=[u])
simple("nested_wrap_recursive", A(C("Wrap"), A(C("Wrap"), T)), type=Prop)
simple("nested_wrap_function", Pi(Nat, A(C("Wrap"), T)), type=Prop)
simple("nested_proof_beside", A(C("Wrap"), T), Nat, type=Prop)
simple("nested_unsafe_left", Pi(LT, Nat), unsafe=True)
simple("nested_unsafe_uneven", A(C("List", 0), A(C("Neg"), T)), unsafe=True)
simple("sort_undeclared", type=S(v), levels=[u])
simple("sort_u1_with_u", S(u), type=S(succ(u)), levels=[u], result=C("T", u))
simple("sort_u1_with_u_same", S(u), type=S(succ(succ(u))), levels=[u], result=C("T", u))
simple("sort_u1_with_u_no_level", type=S(succ(u)), levels=[u], result=C("T"))
simple("sort_max", S(u), S(v), type=S(succ(mx(u, v))), levels=[u, v], result=C("T", u, v))
simple("sort_max_plain", S(u), S(v), type=S(succ(mx(succ(u), v))), levels=[u, v], result=C("T", u, v))
simple("sort_max_succ", S(u), S(v), type=S(mx(succ(succ(u)), succ(succ(v)))), levels=[u, v], result=C("T", u, v))
simple("sort_imax_zero", type=S(imx(u, 0)), levels=[u], result=C("T", u))
simple("sort_imax_zero_with_nat", Nat, type=S(imx(u, 0)), levels=[u], result=C("T", u))
simple("sort_max_zero_with_nat", Nat, type=S(mx(0, 0)))
simple("sort_imax_with_nat", Nat, type=S(imx(succ(0), u)), levels=[u], result=C("T", u))
simple("sort_u_plus", Nat, type=S(imx(0, succ(u))), levels=[u], result=C("T", u))
simple("swapped_levels", C("T", v, u), type=S(succ(0)), levels=[u, v], result=C("T", u, v))
simple("equal_levels", C("T", mx(u, u)), type=S(succ(0)), levels=[u], result=C("T", u))
simple("result_level_equal", type=S(succ(0)), levels=[u], result=C("T", mx(u, u)))
simple("marked_result", result=Marked(T))
simple("marked_constructor", Nat, result=Marked(Pi(Nat, T)))
simple("marked_field", Marked(T))
simple("marked_type", type=Marked(Type))
simple("marked_nested", A(C("List", 0), Marked(T)), LT)
simple("type_is_function", type=Pi(Nat, Type), result=A(T, C("Nat.zero")))
simple("type_is_function_unapplied", type=Pi(Nat, Type), result=T)
simple("type_is_family", type=C("Family"), result=A(T, C("Nat.zero")))
simple("type_is_family_params", type=C("Family"), result=A(T, C("Nat.zero")), params=1)
simple("type_is_let", type=Let(S(succ(succ(0))), Type, Pi(Nat, V(1))), result=A(T, C("Nat.zero")))
simple("type_is_no_type", type=C("Nat.zero"))
simple("type_is_nat", type=Nat)
simple("type_is_annotated", type=A(C("outParam", succ(succ(0))), Type))
for count in (1, 2, 2**32, 2**63 - 1, 2**63, 2**70): simple(f"parameters_{count}", params=count)
for count in (2**32 + 1, 2**63 + 1): simple(f"parameters_{count}", Type, type=Pi(Type, Type), result=A(T, V(0)), params=count)

TP = lambda i: A(T, V(i))
def with_parameter(name, *fields, result=None, type=Pi(Type, Type), domain=Type, params=1, before=None, **more):
    """T (α : Type) of one constructor; its first binder is α"""
    simple(name, domain, *fields, result=result or TP(len(fields)), type=type, params=params, **more)
with_parameter("p_plain", V(0))
with_parameter("p_recursive", TP(0), V(1))
with_parameter("p_uneven", A(T, Nat))
with_parameter("p_uneven_erased", A(Lam(Type, C("Unit")), A(T, Nat)))
with_parameter("p_uneven_nested", A(C("List", 0), A(T, Nat)))
with_parameter("p_uneven_phantom", A(C("Phantom"), A(T, A(T, V(0)))))
with_parameter("p_uneven_converted", A(T, A(C("Id"), V(0))))
with_parameter("p_uneven_result", V(0), result=A(T, Nat))
with_parameter("p_unapplied", A(Lam(Pi(Type, Type), C("Unit")), T))
with_parameter("p_nested", A(C("List", 0), TP(0)), V(1))
with_parameter("p_nested_both", A(C("List", 0), TP(0)), A(C("List", 0), V(1)), A(C("Fun"), A(C("List", 0), TP(2))))
with_parameter("p_nested_domain", A(C("List", 0), TP(0)), domain=A(Lam(S(succ(succ(0))), V(0)), Type))
with_parameter("p_domain_reduces", domain=A(Lam(S(succ(succ(0))), V(0)), Type))
with_parameter("p_domain_other", domain=Nat, result=A(T, V(0)))
with_parameter("p_domain_other_level", domain=S(succ(succ(0))), result=A(T, V(0)))
with_parameter("p_annotated", V(0), type=Pi(A(C("outParam", succ(succ(0))), Type), Type))
with_parameter("p_annotated_twice", A(C("optParam", succ(0)), A(C("outParam", succ(0)), Nat), C("Nat.zero")), A(C("autoParam", succ(0)), Nat, C("Nat.zero")))
with_parameter("p_as_index", TP(0), params=0)
with_parameter("p_index_uneven", A(T, Nat), params=0, type=Pi(Type, S(succ(succ(0)))))
with_parameter("p_in_prop", V(0), type=Pi(Type, Prop))
with_parameter("p_field_in_result", params=0, type=Pi(Type, Prop))
with_parameter("p_too_many", V(0), params=2)
with_parameter("p_too_few_binders", params=1, result=Pi(Nat, A(T, V(1))))
simple("p_no_binder", type=Pi(Type, Type), params=1, result=A(T, Nat))
simple("p_no_binder_nested", type=Pi(Type, Type), params=1, result=A(C("Id"), Pi(Type, A(T, V(0)))))
simple("index_told", Nat, type=Pi(Nat, Prop), result=A(T, V(0)))
simple("index_told_inside", Nat, type=Pi(Nat, Prop), result=A(T, A(C("Nat.succ"), V(0))))
simple("index_told_one_of_two", Nat, Nat, type=Pi(Nat, Prop), result=A(T, V(0)))
simple("index_told_of_reduced", Nat, type=Pi(Nat, Prop), result=A(T, A(C("Nat.succ"), V(0))), levels=[])
simple("index_of_itself", type=Pi(Type, S(succ(succ(0)))), result=A(T, A(T, Nat)))
simple("index_field_of_itself", A(T, A(T, Nat)), type=Pi(Type, S(succ(succ(0)))), result=A(T, Nat))
simple("index_nested_itself", A(C("List", succ(0)), A(T, A(T, Nat))), type=Pi(Type, S(succ(succ(0)))), result=A(T, Nat))
simple("index_erased_itself", A(T, A(C("Const"), Nat)), type=Pi(Type, S(succ(succ(0)))), result=A(T, A(C("Const"), Nat)))
simple("index_nested", Nat, A(C("List", 0), A(T, C("Nat.zero"))), type=Pi(Nat, Type), result=A(T, V(1)))
simple("index_nested_local", Nat, A(C("List", 0), A(T, V(0))), type=Pi(Nat, Type), result=A(T, V(1)))
simple("index_vector_of_itself", A(C("Vec"), T, C("T.size")), type=Type)
simple("nested_vec_in_vec", A(C("Vec"), A(C("Vec"), T, C("Nat.zero")), C("Nat.zero")))

@case
def accessible(f):
    acc = lambda *a: A(C("Acc", u), *a)
    f.inductive(2, ("Acc", Pi(S(u), Pi(V(0), V(1), Prop), V(1), Prop), [
        ("Acc.intro", Pi(S(u), Pi(V(0), V(1), Prop), V(1), Pi(V(2), A(V(2), V(0), V(1)), acc(V(4), V(3), V(1))), acc(V(3), V(2), V(1))))]), levels=[u])
@case
def no_types(f): f.inductive(0, ("Good", Type, [])); f.lines[-1]["inductive"]["types"] = []
@case
def no_constructors(f): f.inductive(0, ("T", Type, [])); f.inductive(0, ("P", Prop, []))
def mutual(name, first, second, *constructors, params=0, **more):
    """A and B together, each with its constructors"""
    a, b = constructors
    cases[name] = lambda f: f.inductive(params, ("A", first, a), ("B", second, b), **more)
CA, CB = C("A"), C("B")
mutual("m_plain", Type, Type, [("A.mk", Pi(CB, CA)), ("A.nil", CA)], [("B.mk", Pi(CA, CB))])
mutual("m_props", Prop, Prop, [("A.mk", Pi(CB, CA))], [("B.mk", CB)])
mutual("m_prop_no_constructors", Prop, Prop, [], [])
mutual("m_other_universe", Type, S(succ(succ(0))), [], [])
mutual("m_equal_universe", Type, S(mx(succ(0), 0)), [("A.mk", CA)], [("B.mk", CB)])
mutual("m_incomparable_universe", S(mx(u, v)), S(mx(v, u)), [], [], levels=[u, v])
mutual("m_same_name", Type, Type, [], []); cases["m_same_name"] = lambda f: f.inductive(0, ("A", Type, []), ("A", Type, []))
mutual("m_same_constructor", Type, Type, [("A.mk", CA)], [("A.mk", CB)])
mutual("m_negative", Type, Type, [("A.mk", Pi(Pi(CB, Nat), CA))], [("B.mk", CB)])
mutual("m_wrong_result", Type, Type, [("A.mk", CB)], [("B.mk", CA)])
mutual("m_nested", Type, Type, [("A.mk", Pi(A(C("List", 0), CB), CA))], [("B.mk", Pi(A(C("List", 0), CA), A(C("List", 0), CB), CB))])
mutual("m_nested_mutual", Type, Type, [("A.mk", Pi(A(C("Mb"), CB), CA))], [("B.mk", Pi(A(C("Ma"), CA), A(C("Ma"), CB), CB))])
mutual("m_parameters", Pi(Type, Type), Pi(A(Lam(S(succ(succ(0))), V(0)), Type), Type), [("A.mk", Pi(Type, A(CB, V(0)), A(CA, V(1))))], [("B.mk", Pi(Type, A(CB, V(0))))], params=1)
mutual("m_parameters_differ", Pi(Type, Type), Pi(Nat, Type), [], [], params=1)
mutual("m_parameter_missing", Pi(Type, Type), Type, [], [], params=1)
mutual("m_parameter_uneven", Pi(Type, Type), Pi(Type, Type), [("A.mk", Pi(Type, A(CB, Nat), A(CA, V(1))))], [], params=1)
mutual("m_indices", Pi(Type, Nat, Type), Pi(Type, Type), [("A.mk", Pi(Type, A(CB, V(0)), A(CA, V(1), C("Nat.zero"))))], [("B.mk", Pi(Type, Nat, A(CA, V(1), V(0)), A(CB, V(2))))], params=1)
@case
def twice(f): f.inductive(0, ("T", Type, [("T.mk", T)])); f.inductive(0, ("T", Type, []))
@case
def constructor_taken(f): f.axiom("T.mk", Type); f.inductive(0, ("T", Type, [("T.mk", T)]))
@case
def recursor_taken(f): f.axiom("T.rec", Type); f.inductive(0, ("T", Type, [("T.mk", T)]))
@case
def nested_recursor_taken(f): f.axiom("T.rec_1", Type); f.inductive(0, ("T", Type, [("T.mk", Pi(LT, T))]))
@case
def nested_recursor_is_constructor(f): f.inductive(0, ("T", Type, [("T.rec_1", Pi(LT, T))]))
@case
def constructor_is_recursor(f): f.inductive(0, ("T", Type, [("T.rec", T)]))
@case
def constructor_is_type(f): f.inductive(0, ("T", Type, [("T", T)]))
@case
def constructor_twice(f): f.inductive(0, ("T", Type, [("T.mk", T), ("T.mk", T)]))
@case
def constructor_named_otherwise(f): f.inductive(0, ("T", Type, [("other", Pi(LT, T))]))
@case
def auxiliary_name_taken(f):
    f.axiom("_nested.List_1", Type)
    f.inductive(0, ("T", Type, [("T.mk", Pi(LT, T))]))
@case
def auxiliary_name_declared(f): f.inductive(0, ("_nested.List_1", Type, [("_nested.List_1.nil", C("_nested.List_1"))]))
@case
def auxiliary_name_unused(f): f.inductive(0, ("_nested.T", Type, []))
@case
def numbered_name(f):
    name = ("T", 5)
    f.inductive(0, (name, Type, [(("T", 5, "mk"), Pi(A(C("List", 0), C(name)), C(name)))]))
    f.inductive(0, ("U", Type, [("U.mk", Pi(A(C("List", 0), C("U")), C(name), C("U")))]))
    f.inductive(1, (("N", 7), Pi(Type, Type), [(("N", 7, 1), Pi(Type, V(0), A(C(("N", 7)), V(1))))]))
    f.inductive(0, ("W", Type, [("W.mk", Pi(A(C(("N", 7)), C("W")), C("W")))]))
@case
def two_nested_after_each_other(f):
    f.inductive(1, ("Tree", Pi(Type, Type), [("Tree.node", Pi(Type, V(0), A(C("List", 0), A(C("Tree"), V(1))), A(C("Tree"), V(2))))]))
    f.inductive(0, ("T", Type, [("T.mk", Pi(A(C("Tree"), T), T))]))
    f.inductive(0, ("R", Type, [("R.mk", Pi(A(C("Tree"), A(C("Tree"), C("R"))), C("R")))]))
@case
def outparam_is_the_type(f):
    f.inductive(1, ("semiOutParam", Pi(Type, Type), [("semiOutParam.mk", Pi(Type, V(0), A(C("semiOutParam"), V(1))))]))
    f.inductive(1, ("Uses", Pi(Type, Type), [("Uses.mk", Pi(Type, A(C("semiOutParam"), A(C("Uses"), V(0))), A(C("Uses"), V(1))))]))
@case
def outparam_is_recursive(f):
    s = C("semiOutParam")
    f.inductive(1, ("semiOutParam", Pi(Type, Type), [("semiOutParam.nil", Pi(Type, A(s, V(0)))), ("semiOutParam.mk", Pi(Type, A(s, V(0)), A(s, V(1))))]))
@case
def optparam_mismatch(f):
    f.axiom("X", Type); f.axiom("x", C("X"))
    f.inductive(1, ("T", Pi(A(C("optParam", succ(0)), Nat, C("Nat.zero")), Type), [("T.mk", Pi(Nat, TP(0)))]))
@case
def structure_inside(f):
    f.inductive(0, ("Pair", Type, [("Pair.mk", Pi(Nat, Nat, C("Pair")))]))
    f.inductive(0, ("T", Pi(Nat, Type), [("T.mk", Pi(C("Pair"), A(T, Proj("Pair", 0, V(0))), A(T, Proj("Pair", 1, V(1)))))]))
@case
def structure_in_the_way(f):
    f.inductive(0, ("Box", S(succ(succ(0))), [("Box.mk", Pi(Type, C("Box")))]))
    f.inductive(0, ("T", Type, [("T.mk", Pi(Proj("Box", 0, A(C("Box.mk"), T)), T))]))
    f.inductive(0, ("Q", Type, [("Q.mk", Pi(Pi(Proj("Box", 0, A(C("Box.mk"), C("Q"))), Nat), C("Q")))]))
@case
def container_of_one_level_more(f):
    f.inductive(1, ("Big", Pi(S(succ(u)), S(succ(succ(u)))), [("Big.mk", Pi(S(succ(u)), S(succ(u)), V(1), A(C("Big", u), V(2))))]), levels=[u])
    f.inductive(0, ("T", S(succ(succ(0))), [("T.mk", Pi(A(C("Big", succ(0)), T), T))]))
    f.inductive(0, ("Z", Type, [("Z.mk", Pi(A(C("Big", 0), C("Z")), C("Z")))]))
@case
def container_with_parameter_after_index(f):
    f.inductive(2, ("K", Pi(Type, Nat, Type), [("K.mk", Pi(Type, Nat, V(1), A(C("K"), V(2), V(1))))]))
    f.inductive(0, ("T", Type, [("T.mk", Pi(A(C("K"), T, C("Nat.zero")), T))]))
    f.inductive(0, ("Y", Type, [("Y.mk", Pi(Nat, A(C("K"), C("Y"), V(0)), C("Y")))]))
@case
def container_unsafe(f):
    f.inductive(1, ("Un", Pi(Type, Type), [("Un.mk", Pi(Type, V(0), A(C("Un"), V(1))))]), unsafe=True)
    f.inductive(0, ("T", Type, [("T.mk", Pi(A(C("Un"), T), T))]))
    f.inductive(0, ("Us", Type, [("Us.mk", Pi(A(C("Un"), C("Us")), C("Us")))]), unsafe=True)
@case
def recursor_left_out_is_used(f):
    f.inductive(0, ("T", Type, [("T.mk", T)]))
    f.inductive(0, ("Other", Type, [("Other.mk", Pi(Nat, C("Other")))]))
    f.definition("use", Pi(T, Nat), Lam(T, A(C("T.rec", succ(0)), Lam(T, Nat), C("Nat.zero"), V(0))))
    f.definition("same", A(C("Eq", succ(0)), Nat, A(C("use"), C("T.mk")), C("Nat.zero")), A(C("Eq.refl", succ(0)), Nat, C("Nat.zero")))
@case
def level_names_taken(f):
    f.inductive(0, ("T", S(succ(mx(u, "u_1"))), [("T.mk", C("T", u, "u_1"))]), levels=[u, "u_1"])
    f.definition("use", Pi(C("T", 0, 0), Nat), Lam(C("T", 0, 0), A(C("T.rec", succ(0), 0, 0), Lam(C("T", 0, 0), Nat), C("Nat.zero"), V(0))))

# --- universe levels: two random ones, the second often made from the first by a law or a small slip
LEVEL_FILES = 6
LEVELS_EACH = 150
def random_level(chosen, depth):
    if depth == 0 or chosen.random() < 0.2: return chosen.choice([0, 0, u, v, "w", succ(0)])
    kind = chosen.choice(["succ", "max", "max", "imax", "imax"])
    return (kind, *(random_level(chosen, depth - 1) for _ in range(1 if kind == "succ" else 2)))
def near_level(chosen, level):
    """the level rewritten at random places, mostly by laws that hold"""
    if not isinstance(level, tuple): return chosen.choice([level] * 6 + [mx(level, level), mx(level, 0), imx(succ(0), level), imx(level, level), succ(level)])
    kind, *sides = level
    sides = [near_level(chosen, side) for side in sides]
    if kind == "succ": return chosen.choice([("succ", *sides)] * 5 + [mx(succ(sides[0]), sides[0])])
    one, other = sides
    laws = [(kind, one, other)] * 6 + [mx(one, imx(one, other)), mx(imx(one, other), other)]
    if kind == "max": laws += [mx(other, one)] * 3 + [mx(one, mx(other, one)), imx(one, other)]
    if isinstance(other, tuple) and other[0] in ("max", "imax"): laws += [mx((kind, one, other[1]), (kind, one, other[2])), (other[0], (kind, one, other[1]), other[2])] * 2
    return chosen.choice(laws)
def level_pair(chosen):
    one = random_level(chosen, chosen.randint(1, 4))
    return one, near_level(chosen, one) if chosen.random() < 0.7 else random_level(chosen, chosen.randint(1, 4))
def levels_file(seed):
    def make(f):
        chosen = random.Random(seed)
        for at in range(LEVELS_EACH):
            one, other = level_pair(chosen)
            f.definition(f"same{at}", S(succ(one)), S(other), levels=[u, v, "w"])
            f.definition(f"instance{at}", S(succ(one)), A(C("sorts", other, one), S(other)), levels=[u, v, "w"])
            f.inductive(0, (f"In{at}", S(one), [(f"In{at}.mk", Pi(S(other), C(f"In{at}", u, v, "w")))]), levels=[u, v, "w"])
            uses_of_odd_levels(f, at, one, other)
    return make
def uses_of_odd_levels(f, at, one, other):
    """constants whose types hold the levels, taken at their own parameters, at others, and at others in another order"""
    named = [u, v, "w"]
    f.axiom(f"takes{at}", Pi(S(one), Prop), levels=named)
    f.axiom(f"proof{at}", Pi(S(one), A(C(f"takes{at}", *named), V(0))), levels=named)
    f.inductive(1, (f"Holds{at}", Pi(S(one), S(succ(mx(one, other)))), [(f"Holds{at}.mk", Pi(S(one), S(other), A(C(f"Holds{at}", *named), V(1))))]), levels=named)
    f.inductive(0, (f"Rec{at}", S(succ(succ(mx(one, other)))), [(f"Rec{at}.mk", Pi(A(C("List", succ(mx(one, other))), C(f"Rec{at}", *named)), C(f"Rec{at}", *named)))]), levels=named)
    size = S(succ(mx(one, other)))
    f.inductive(1, (f"Box{at}", Pi(size, size), [(f"Box{at}.mk", Pi(size, V(0), S(other), Pi(S(one), S(other)), A(C(f"Box{at}", *named), V(3))))]), levels=named)
    for name, given in {"Nested": named, "NestedTurned": [v, u, "w"]}.items():
        within = level_with(succ(mx(one, other)), dict(zip(named, given)))
        f.inductive(0, (f"{name}{at}", S(within), [(f"{name}{at}.mk", Pi(A(C(f"Box{at}", *given), C(f"{name}{at}", *named)), C(f"{name}{at}", *named)))]), levels=named)
    for way, given in {"alike": named, "turned": [v, u, "w"], "fixed": [u, 0, succ(v)]}.items():
        given_to = dict(zip(named, given))
        for of, level in {"one": one, "other": other}.items():
            level = level_with(level, given_to)
            f.definition(f"{way}_{of}{at}", Pi(S(level), Prop), Lam(S(level), A(C(f"takes{at}", *given), V(0))), levels=named)
            f.theorem(f"{way}_{of}_proof{at}", Pi(S(level), A(C(f"takes{at}", *given), V(0))), Lam(S(level), A(C(f"proof{at}", *given), V(0))), levels=named)
            f.definition(f"{way}_{of}_held{at}", Pi(S(level), S(level), A(C(f"Holds{at}", *given), V(1))), Lam(S(level), Lam(S(level), A(C(f"Holds{at}.mk", *given), V(1), V(0)))), levels=named)
def level_with(level, given):
    if isinstance(level, tuple): return (level[0], *(level_with(side, given) for side in level[1:]))
    return given.get(level, level)
def sorts(f): f.definition("sorts", Pi(S(succ(u)), S(succ(u))), Lam(S(succ(u)), V(0)), levels=[u, v])
for seed in range(LEVEL_FILES):
    def with_sorts(f, make=levels_file(seed)):
        sorts(f)
        make(f)
    cases[f"levels_{seed}"] = with_sorts

# --- sameness: each pair stated equal, by `Eq.refl` of the first
def same(f, name, type, one, other, *context, level=succ(0), levels=()):
    """for all of the context the two are equal"""
    f.definition(name, Pi(*context, A(C("Eq", level), type, one, other)), wrapped(context, A(C("Eq.refl", level), type, one)), levels=levels)
def wrapped(context, body):
    for domain in reversed(context): body = Lam(domain, body)
    return body
def structures(f):
    f.inductive(0, ("P", Type, [("P.mk", Pi(Nat, Nat, C("P")))]))
    f.inductive(1, ("Dep", Pi(Pi(Nat, Type), Type), [("Dep.mk", Pi(Pi(Nat, Type), Nat, A(V(1), V(0)), A(C("Dep"), V(2))))]))
    f.inductive(0, ("Point", Type, [("Point.mk", C("Point"))]))
    f.inductive(1, ("Tagged", Pi(Type, Type), [("Tagged.mk", Pi(Type, A(C("Tagged"), V(0))))]))
    f.inductive(0, ("True", Prop, [("True.intro", C("True"))]))
    f.inductive(0, ("Rose", Type, [("Rose.mk", Pi(Nat, C("Rose"), C("Rose")))]))
    f.inductive(2, ("And", Pi(Prop, Prop, Prop), [("And.intro", Pi(Prop, Prop, V(1), V(1), A(C("And"), V(3), V(2))))]))
    f.inductive(2, ("Ex", Pi(Type, Pi(V(0), Prop), Prop), [("Ex.mk", Pi(Type, Pi(V(0), Prop), V(1), A(V(1), V(0)), A(C("Ex"), V(3), V(2))))]))
    f.axiom("prop", Prop)
    f.axiom("other", Prop)
    f.axiom("n", Nat)
    f.axiom("m", Nat)
def P(field, of): return Proj("P", field, of)

ZERO = C("Nat.zero")
@case
def structure_eta(f):
    structures(f)
    p, mk = C("P"), C("P.mk")
    same(f, "eta", p, V(0), A(mk, P(0, V(0)), P(1, V(0))), p)
    same(f, "eta_back", p, A(mk, P(0, V(0)), P(1, V(0))), V(0), p)
    same(f, "swapped", p, V(0), A(mk, P(1, V(0)), P(0, V(0))), p)
    same(f, "of_two", p, V(0), A(mk, P(0, V(0)), P(1, V(1))), p, p)
    same(f, "by_fields", Nat, P(0, A(mk, V(0), ZERO)), V(0), Nat)
    same(f, "by_other_field", Nat, P(1, A(mk, V(0), ZERO)), V(0), Nat)
    same(f, "third_field", Nat, P(2, V(0)), P(2, V(0)), p)
    same(f, "far_field", Nat, P(1 << 32, V(0)), P(0, V(0)), p)
    same(f, "named_otherwise", Nat, Proj("Dep", 0, V(0)), P(0, V(0)), p)
    rose = C("Rose")
    same(f, "recursive_has_none", rose, V(0), A(C("Rose.mk"), Proj("Rose", 0, V(0)), Proj("Rose", 1, V(0))), rose)
    dep = A(C("Dep"), V(0))
    same(f, "dependent", A(C("Dep"), V(1)), V(0), A(C("Dep.mk"), V(1), Proj("Dep", 0, V(0)), Proj("Dep", 1, V(0))), Pi(Nat, Type), dep)
    motive = Lam(p, Nat)
    same(f, "recursor_on_variable", Nat, A(C("P.rec", succ(0)), motive, Lam(Nat, Lam(Nat, V(1))), V(0)), P(0, V(0)), p)
    same(f, "recursor_other_field", Nat, A(C("P.rec", succ(0)), motive, Lam(Nat, Lam(Nat, V(0))), V(0)), P(0, V(0)), p)
@case
def units(f):
    structures(f)
    point = C("Point")
    same(f, "points", point, V(0), V(1), point, point)
    same(f, "empties", C("False"), V(0), V(1), C("False"), C("False"), level=0)
    same(f, "tagged", A(C("Tagged"), Nat), V(0), V(1), A(C("Tagged"), Nat), A(C("Tagged"), Nat))
    same(f, "functions_to_points", Pi(Nat, point), V(0), V(1), Pi(Nat, point), Pi(Nat, point))
    same(f, "numbers", Nat, V(0), V(1), Nat, Nat)
    same(f, "pairs_of_points", A(C("Odd1"), point), V(0), V(1), A(C("Odd1"), point), A(C("Odd1"), point))
@case
def functions_eta(f):
    structures(f)
    arrow = Pi(Nat, Nat)
    same(f, "eta", arrow, V(0), Lam(Nat, A(V(1), V(0))), arrow)
    same(f, "eta_back", arrow, Lam(Nat, A(V(1), V(0))), V(0), arrow)
    same(f, "eta_of_two", arrow, V(0), Lam(Nat, A(V(2), V(0))), arrow, arrow)
    same(f, "constant_function", arrow, V(0), Lam(Nat, A(V(1), ZERO)), arrow)
    same(f, "twice", Pi(Nat, Nat, Nat), V(0), Lam(Nat, Lam(Nat, A(V(2), V(1), V(0)))), Pi(Nat, Nat, Nat))
    same(f, "turned", Pi(Nat, Nat, Nat), V(0), Lam(Nat, Lam(Nat, A(V(2), V(0), V(1)))), Pi(Nat, Nat, Nat))
    same(f, "successor", arrow, C("Nat.succ"), Lam(Nat, A(C("Nat.succ"), V(0))))
    same(f, "domains", Pi(Nat, Type), Lam(Nat, V(0)), Lam(C("Unit"), V(0)))
@case
def proofs(f):
    structures(f)
    prop, other = C("prop"), C("other")
    f.axiom("one", prop)
    f.axiom("two", prop)
    f.axiom("three", other)
    same(f, "irrelevant", prop, C("one"), C("two"), level=0)
    same(f, "of_another", prop, C("one"), C("three"), level=0)
    same(f, "propositions", Prop, prop, other)
    both = A(C("And"), prop, other)
    same(f, "first_of_both", prop, Proj("And", 0, V(0)), C("one"), both, level=0)
    f.definition("taken", Pi(both, other), Lam(both, Proj("And", 1, V(0))))
    f.definition("taken_wrongly", Pi(both, prop), Lam(both, Proj("And", 1, V(0))))
    some = A(C("Ex"), Nat, Lam(Nat, C("True")))
    f.definition("witness", Pi(some, Nat), Lam(some, Proj("Ex", 0, V(0))))
    f.definition("witness_proof", Pi(some, C("True")), Lam(some, Proj("Ex", 1, V(0))))
    boxed = A(C("PropBox"), Nat)
    f.definition("boxed_data", Pi(boxed, Nat), Lam(boxed, Proj("PropBox", 0, V(0))))
    f.definition("boxed_by_recursor", Pi(boxed, Nat), Lam(boxed, A(C("PropBox.rec", succ(0)), Nat, Lam(boxed, Nat), Lam(Nat, V(0)), V(0))))
    f.definition("boxed_by_recursor_to_proof", Pi(boxed, C("True")), Lam(boxed, A(C("PropBox.rec"), Nat, Lam(boxed, C("True")), Lam(Nat, C("True.intro")), V(0))))
    lifted = S(imx(succ(0), 0))
    f.definition("hidden_prop", lifted, prop)
    f.axiom("hidden", C("hidden_prop"))
    same(f, "irrelevant_when_hidden", C("hidden_prop"), C("hidden"), C("one"), level=0)
@case
def cast_by_equality(f):
    """an equality whose recursor goes by the type alone, unlike that of basics, which has one parameter only"""
    structures(f)
    f.inductive(2, ("Same", Pi(S(u), V(0), V(1), Prop), [("Same.refl", Pi(S(u), V(0), A(C("Same", u), V(1), V(0), V(0))))]), levels=[u])
    n, m = C("n"), C("m")
    def equal(one, other): return A(C("Same", succ(0)), Nat, one, other)
    motive = Lam(Nat, Lam(equal(n, V(0)), Nat))
    def cast(at, value): return A(C("Same.rec", succ(0), succ(0)), Nat, n, motive, value, at, V(0))
    same(f, "by_any_proof", Nat, cast(n, m), m, equal(n, n))
    same(f, "by_proof_of_another", Nat, cast(m, m), m, equal(n, m))
    same(f, "to_another_value", Nat, cast(n, m), n, equal(n, n))
    same(f, "after_computing", Nat, cast(A(Lam(Nat, V(0)), n), m), m, equal(n, A(Lam(Nat, V(0)), n)))
OPERATIONS = {
    "add": lambda a, b: a + b, "sub": lambda a, b: max(a - b, 0), "mul": lambda a, b: a * b, "pow": lambda a, b: a**b if b < 1 << 10 else 0,
    "gcd": math.gcd, "mod": lambda a, b: a % b if b else a, "div": lambda a, b: a // b if b else 0, "beq": lambda a, b: a == b, "ble": lambda a, b: a <= b,
    "land": lambda a, b: a & b, "lor": lambda a, b: a | b, "xor": lambda a, b: a ^ b, "shiftLeft": lambda a, b: a << b if b < 1 << 10 else 0, "shiftRight": lambda a, b: a >> b if b < 1 << 10 else 0}
OPERANDS = [0, 1, 2, 3, 63, 64, (1 << 32) - 1, 1 << 32, (1 << 63) - 1, 1 << 64, (1 << 100) + 7]
def computed(f):
    """what the kernel computes by name: here only stated, so that nothing else can give the value"""
    f.inductive(0, ("Bool", Type, [("Bool.false", C("Bool")), ("Bool.true", C("Bool"))]))
    for name in OPERATIONS: f.axiom(f"Nat.{name}", Pi(Nat, Nat, C("Bool") if name in ("beq", "ble") else Nat))
def value_term(value): return C(f"Bool.{str(value).lower()}") if isinstance(value, bool) else Num(value)
@case
def numerals_computed(f):
    computed(f)
    for name, operation in OPERATIONS.items():
        for at, one in enumerate(OPERANDS):
            for by, other in enumerate(OPERANDS):
                value = operation(one, other)
                type = C("Bool") if isinstance(value, bool) else Nat
                wrong = not value if isinstance(value, bool) else value + 1
                term = A(C(f"Nat.{name}"), Num(one), Num(other))
                same(f, f"{name}_{at}_{by}", type, term, value_term(value))
                same(f, f"{name}_{at}_{by}_wrong", type, term, value_term(wrong))
@case
def numerals_and_constructors(f):
    computed(f)
    succ_of, add = lambda of: A(C("Nat.succ"), of), lambda one, other: A(C("Nat.add"), one, other)
    same(f, "zero", Nat, Num(0), ZERO)
    same(f, "zero_back", Nat, ZERO, Num(0))
    same(f, "three", Nat, Num(3), succ_of(succ_of(succ_of(ZERO))))
    same(f, "three_mixed", Nat, succ_of(Num(2)), Num(3))
    same(f, "three_is_two", Nat, succ_of(Num(2)), Num(2))
    same(f, "huge", Nat, succ_of(Num((1 << 200) - 1)), Num(1 << 200))
    same(f, "variable_successor", Nat, succ_of(V(0)), Num(1), Nat)
    same(f, "variable_sum", Nat, add(V(0), Num(0)), V(0), Nat)
    same(f, "sum_with_zero_constant", Nat, add(ZERO, succ_of(ZERO)), Num(1))
    same(f, "sum_of_successor", Nat, add(succ_of(Num(4)), Num(1)), Num(6))
    motive = Lam(Nat, Nat)
    same(f, "recursor", Nat, A(C("Nat.rec", succ(0)), motive, Num(7), Lam(Nat, Lam(Nat, V(1))), Num(5)), Num(4))
    same(f, "recursor_on_zero", Nat, A(C("Nat.rec", succ(0)), motive, Num(7), Lam(Nat, Lam(Nat, V(1))), Num(0)), Num(7))
    same(f, "of_no_number", C("Unit"), Num(0), C("Unit.unit"))
@case
def texts(f):
    computed(f)
    f.definition("Char.ofNat", Pi(Nat, C("Char")), Num(0))
    f.inductive(0, ("Char", Type, [("Char.mk", Pi(Nat, C("Char")))]))
    f.axiom("Char.ofNat", Pi(Nat, C("Char")))
    characters = A(C("List", 0), C("Char"))
    f.inductive(0, ("String", Type, [("String.ofList", Pi(characters, C("String")))]))
    string = C("String")
    def text(*points):
        made = A(C("List.nil", 0), C("Char"))
        for point in reversed(points): made = A(C("List.cons", 0), C("Char"), A(C("Char.ofNat"), Num(point)), made)
        return A(C("String.ofList"), made)
    for name, word in {"empty": "", "word": "ab", "wide": "aß→😀", "line": 'a\n"\\\t', "null": "\0x"}.items():
        points = [ord(letter) for letter in word]
        same(f, name, string, Str(word), text(*points))
        same(f, f"{name}_back", string, text(*points), Str(word))
        same(f, f"{name}_wrong", string, Str(word), text(*points, 97))
        same(f, f"{name}_field", characters, Proj("String", 0, Str(word)), A(C("String.rec", succ(0)), Lam(string, characters), Lam(characters, V(0)), Str(word)))
    same(f, "composed_or_not", string, Str("é"), Str("e\u0301"))
    same(f, "two_words", string, Str("ab"), Str("ba"))
@case
def lets(f):
    structures(f)
    f.definition("used", Nat, Let(Nat, ZERO, V(0)))
    f.definition("used_in_type", Type, Let(Type, Nat, V(0)))
    f.definition("needed", Nat, Let(Type, Nat, A(Lam(V(0), V(0)), ZERO)))
    f.definition("not_known_in_function", Nat, A(Lam(Type, A(Lam(V(0), V(0)), ZERO)), Nat))
    f.definition("wrong_value", Nat, Let(Nat, Nat, ZERO))
    f.definition("no_type", Nat, Let(ZERO, ZERO, ZERO))
    f.definition("unused_wrong", Nat, Let(Type, ZERO, ZERO))
    same(f, "unfolded", Nat, Let(Nat, V(0), A(C("Nat.succ"), V(0))), A(C("Nat.succ"), V(0)), Nat)
    f.definition("loose", Nat, Let(Nat, V(0), ZERO))
@case
def constants_and_levels(f):
    structures(f)
    f.definition("too_few", Nat, C("Eq.refl"))
    f.definition("undeclared_level", S(succ(succ(u))), S(succ(u)))
    f.definition("undeclared_in_constant", S(succ(succ(u))), A(C("sorts", succ(u), 0), S(u)), levels=[v])
    f.definition("twice_named", Nat, ZERO, levels=[u, u])
    f.definition("type_no_type", ZERO, ZERO)
    f.definition("itself", Nat, C("itself"))
    f.definition("itself_partial", Nat, C("itself_partial"), safety="partial")
    f.definition("itself_unsafe", Nat, C("itself_unsafe"), safety="unsafe")
    f.definition("uses_unsafe", Nat, C("itself_unsafe"))
    f.definition("unsafe_in_type", A(Lam(Nat, Nat), C("itself_unsafe")), ZERO)
    f.definition("partial", Nat, ZERO, safety="partial")
    f.definition("uses_partial", Nat, C("partial"))
    f.definition("partial_uses_partial", Nat, C("partial"), safety="partial")
    f.definition("unsafe_uses_both", Nat, A(Lam(Nat, C("partial")), C("itself_unsafe")), safety="unsafe")
    f.definition("applied_no_function", Nat, A(ZERO, ZERO))

if __name__ == "__main__":
    shutil.rmtree(OUT, ignore_errors=True)
    OUT.mkdir()
    for name, make in cases.items():
        f = File()
        basics(f)
        make(f)
        f.write(name)
        said = subprocess.run([WAP, HERE / "recursors.wap", OUT / f"{name}.ndjson"], capture_output=True, text=True).stdout.splitlines()
        f.state_recursors([line.removeprefix("RECURSOR ") for line in said if line.startswith("RECURSOR ")])
        f.write(name)
    print(len(cases), "files")
