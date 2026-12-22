#!/usr/bin/env python3
"""parting.py <file.lean> <Lean's trees> <wean's trees> <command> <width>: the row of compare.sh for two trees that part
in this command, counted from 1: worst or verso, file, command, Lean's side, wean's side, the cause (what Lean reads
at the first node that differs), the source line there."""
import json
import re
import sys

HIDDEN_PREFIX = "Lean.Parser."
VERSO = "verso"  # in the kinds of Lean's structured doc comments
TOKEN = re.compile(r'"(?:[^"\\]|\\.)*"|`(?:«[^»]*»|[^ ()«])+|[()]|(?:«[^»]*»|[^ ()«"])+')
GAP = re.compile(r"\s+|--[^\n]*")


def tokens(tree):
    """a node's kind is one token with its parenthesis; each with its place in the text"""
    found, open_at = [], None
    for match in TOKEN.finditer(tree):
        if match[0] == "(":
            open_at = match.start()
        elif open_at is not None:
            found.append(("(" + match[0], open_at))
            open_at = None
        else:
            found.append((match[0], match.start()))
    return found


def written(token):
    """the token as it stands in the source, empty for one that does not"""
    if token[0] == '"':
        return json.loads(token, strict=False)
    return token[1:] if token[0] == "`" else ""


def named(token):
    if token is None:
        return "nothing"
    if token[0] == "(":
        return token[1:].removeprefix(HIDDEN_PREFIX)
    if token[0] == '"':
        return "the atom " + token
    return {"`": "a name", ")": "no more children", "-": "a missing part"}.get(token[0], token)


def cause_of(kind, other):
    """a node Lean makes is the cause whatever wean has there"""
    return named(kind) if kind and kind[0] == "(" and kind != "(null" else f"{named(kind)}, wean {named(other)}"


def after_gap(source, place):
    """past blanks and comments, but not doc comments, which are syntax"""
    while True:
        if source.startswith("/-", place) and source[place + 2 : place + 3] not in ("-", "!"):
            depth, place = 1, place + 2
            while depth and place < len(source):
                mark = source[place : place + 2]
                depth += {"/-": 1, "-/": -1}.get(mark, 0)
                place += 2 if mark in ("/-", "-/") else 1
        elif gap := GAP.match(source, place):
            place = gap.end()
        else:
            return place


def place_after(source, read):
    """where the source goes on after these tokens"""
    place = 0
    for token in read:
        if text := written(token).strip():
            place = after_gap(source, place)
            if (at := source.find(text, place)) >= 0:
                place = at + len(text)
    return after_gap(source, place)


def main():
    file, lean_file, wean_file, command, width = sys.argv[1:]
    command, width = int(command), int(width)
    trees = [[line for line in open(name, encoding="utf-8", errors="replace").read().split("\n") if line] for name in (lean_file, wean_file)]
    theirs, ours = (side[command - 1] if command <= len(side) else "" for side in trees)
    source = open(file, encoding="utf-8", errors="replace").read()
    before = [token for tree in trees[0][: command - 1] for token, _ in tokens(tree)]
    if theirs.startswith("error "):
        _, place, message = theirs.split(" ", 2)
        cause, at, line = "Lean stops: " + message, 0, int(place.split(":")[0])
        kind = ""
    else:
        lean, wean = tokens(theirs), tokens(ours)
        same = 0
        while same < min(len(lean), len(wean)) and lean[same][0] == wean[same][0]:
            same += 1
        kind, other = (side[same][0] if same < len(side) else None for side in (lean, wean))
        at = lean[same][1] if same < len(lean) else 0
        cause = "Lean reads on, wean ends" if ours.startswith("parsed ") else cause_of(kind, other)
        line = source.count("\n", 0, place_after(source, before + [token for token, _ in lean[:same]])) + 1
    start = max(0, at - width // 3)
    shown = [("…" if start else "") + tree[start : start + width] + ("…" if len(tree) > start + width else "") for tree in (theirs, ours)]
    lines = source.split("\n")
    text = lines[line - 1].strip()[:width] if line <= len(lines) else ""
    row = ["verso" if VERSO in (kind or "").lower() else "worst", file, str(command), *shown, cause, f"{line}: {text}"]
    print("\t".join(field.replace("\t", " ") for field in row))


main()
