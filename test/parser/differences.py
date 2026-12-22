#!/usr/bin/env python3
"""differences.py <file.lean> <Lean's trees> <wean's trees> <wean's status> <wean's last word on stderr> <seconds> <width>:
the rows of compare.sh, tab separated: class, file, command, Lean's side, wean's side, cause, source line. Read command by
command: a tree of another form and the same meaning (class form) is passed, the first real difference ends the file.
Last a row alike: file, commands alike, all of Lean's, whole or not."""
import json
import re
import sys

TIMED_OUT = 124
PLACED_ERROR = re.compile(r"error (\d+:\d+): (.*)")
UNREAD_IMPORT = re.compile(r"the import \S+ is not read whole: ")
SPLICED = "null"  # the kind of a list or of a part that may be left out
HIDDEN_PREFIX = "Lean.Parser."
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


def meaning(tree):
    """the tree without what is form only: a part left out is written in one way, a list of one is its item, parts left out
    at the end are none, and a word is the same as a keyword or as a name. Kinds, order and nesting stay"""
    open_nodes = [[]]
    for token, _ in tokens(tree):
        if token[0] == "(":
            open_nodes.append([token[1:]])
            continue
        if token == ")":
            kind, *parts = open_nodes.pop()
            while parts and parts[-1] == ():
                parts.pop()
            token = () if not parts else parts[0] if kind == SPLICED and len(parts) == 1 else (kind, *parts)
        elif token == "-":
            token = ()
        else:
            token = written(token)
        open_nodes[-1].append(token)
    return open_nodes[0]


class Comparison:
    def __init__(self, file, lean, wean, width):
        self.file, self.lean, self.wean, self.width = file, lean, wean, width
        self.lines = open(file, encoding="utf-8", errors="replace").read().split("\n")
        self.rows = []

    def add(self, name, at, theirs, ours, cause="", line=""):
        fields = [name, self.file, str(at + 1), theirs, ours, cause, line]
        self.rows.append("\t".join(field.replace("\t", " ") for field in fields))

    def source_line(self, number):
        return self.lines[number - 1].strip()[: self.width] if number <= len(self.lines) else "(the end of the file)"

    def add_parted(self, name, at):
        """two trees, or a tree of wean's where Lean stops or ends"""
        theirs, ours = self.lean[at], self.wean[at]
        lean, wean = tokens(theirs), tokens(ours)
        place = 0
        if stop := PLACED_ERROR.match(theirs):
            cause, line = "Lean stops: " + stop[2], int(stop[1].split(":")[0])
        else:
            same = 0
            while same < min(len(lean), len(wean)) and lean[same][0] == wean[same][0]:
                same += 1
            kind, other = (side[same][0] if same < len(side) else None for side in (lean, wean))
            place = lean[same][1] if same < len(lean) else 0
            cause = "Lean reads on, wean ends" if ours.startswith("parsed ") else cause_of(kind, other)
            before = [token for tree in self.lean[:at] for token, _ in tokens(tree)]
            source = "\n".join(self.lines)
            line = source.count("\n", 0, place_after(source, before + [token for token, _ in lean[:same]])) + 1
        start = max(0, place - self.width // 3)
        shown = [("…" if start else "") + tree[start : start + self.width] + ("…" if len(tree) > start + self.width else "") for tree in (theirs, ours)]
        self.add(name, at, *shown, cause, f"{line}: {self.source_line(line)}")

    def is_passed(self, at):
        """whether the two mean the same here; another form is noted once for each cause"""
        theirs, ours = self.lean[at], self.wean[at]
        if theirs == ours:
            return True
        errors = PLACED_ERROR.match(theirs), PLACED_ERROR.match(ours)
        if all(errors) and errors[0][1] == errors[1][1]:
            self.add("form", at, theirs, ours, "the error in other words", f"{errors[0][1]}: {self.source_line(int(errors[0][1].split(':')[0]))}")
            return True
        if theirs[0] == ours[0] == "(" and meaning(theirs) == meaning(ours):
            self.add_parted("form", at)
            return True
        return False

    def add_real(self, at, failure):
        ours = self.wean[at] if at < len(self.wean) else ""
        stop = PLACED_ERROR.match(ours)
        if not re.match(r"\(|-$|error |parsed ", ours):
            self.add("failed", at, self.source_line(1), f"{failure}: {ours}" if ours else failure)
        elif stop and UNREAD_IMPORT.match(stop[2]):
            self.add("blocked", at, "", stop[2])
        elif stop and self.lean[at].startswith("error "):
            self.add("other-error", at, self.lean[at], ours)
        elif stop:
            self.add("refused", at, f"{stop[1]}: {self.source_line(int(stop[1].split(':')[0]))}", stop[2])
        else:
            self.add_parted("worst", at)


def lines_of(name):
    return [line for line in open(name, encoding="utf-8", errors="replace").read().split("\n") if line]


def main():
    file, lean_file, wean_file, status, said, seconds, width = sys.argv[1:]
    failure = (f"over {seconds} s" if int(status) == TIMED_OUT else f"status {status}") + (f": {said}" if said else "")
    comparison = Comparison(file, lines_of(lean_file), lines_of(wean_file), int(width))
    commands, at = len(comparison.lean), 0
    while at < min(commands, len(comparison.wean)) and comparison.is_passed(at):
        at += 1
    whole = at == commands
    if not whole:
        comparison.add_real(at, failure)
    print(*comparison.rows, "\t".join(["alike", file, str(min(at, commands - 1)), str(commands - 1), str(int(whole))]), sep="\n")


main()
