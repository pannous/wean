#!/usr/bin/env python3
"""same_build.py <ours> <theirs> <package> [<module>…]: whether two builds of a package by lake are alike, module by module.

Each of the first two is a folder that holds the package. Both the files of a module and what was said of it (lake keeps that
in the module's trace) must be alike, but for the folder they stand in: Lean keeps the path of a source in some files. The
modules named are only to be made: Lean makes them otherwise each time. Writes a row for each module: result, module, detail.
"""
import json
import sys
from pathlib import Path

from same_content import PARTS, content

LIBRARY = Path(".lake/build/lib/lean")
FILES = (*PARTS, ".ilean")
# lake's own account of the call, which names the folders
UNSAID = "trace"
SHOWN = 300


def log_of(module: Path, root: Path) -> list[tuple[str, str]] | None:
    """What was said of a module, or nothing if it was not made."""
    trace = Path(f"{module}.trace")
    if not trace.exists() or not Path(f"{module}.olean").exists():
        return None
    entries = json.loads(trace.read_text()).get("log", [])
    return [(entry["level"], entry["message"].replace(str(root), "<>")) for entry in entries if entry["level"] != UNSAID]


def bytes_of(path: Path, root: Path) -> bytes | None:
    """A file with its root named as in any other build; the names have one length, so all else stays where it is."""
    return path.read_bytes().replace(bytes(root), b"/" * len(bytes(root))) if path.exists() else None


def verdict(ours: Path, theirs: Path, our_root: Path, their_root: Path, varies: bool) -> tuple[str, str]:
    said, wanted = log_of(ours, our_root), log_of(theirs, their_root)
    if wanted is None:
        return ("left-out", "Lean does not make it either") if said is None else ("WORST", "wean makes it and Lean does not")
    if said is None:
        return "not-made", "the log of the build says why"
    if varies:
        return "left-out", "Lean makes it otherwise each time; both make it"
    if said != wanted:
        other = next((pair for pair in zip(said, wanted) if pair[0] != pair[1]), (said[-1:], wanted[-1:]))
        return "says-other", f"wean: {other[0]} Lean: {other[1]}"
    unlike = [part for part in FILES if bytes_of(Path(f"{ours}{part}"), our_root) != bytes_of(Path(f"{theirs}{part}"), their_root)]
    if not unlike:
        return "alike", ""
    if ".ilean" not in unlike and content(str(ours)) == content(str(theirs)):
        return "same-content", f"bytes differ by what is shared or by the number of a macro's name: {' '.join(unlike)}"
    return "differs", " ".join(unlike)


def main(ours: str, theirs: str, package: str, *varied: str) -> None:
    roots = [Path(side) / package for side in (ours, theirs)]
    if len(bytes(roots[0])) != len(bytes(roots[1])):
        sys.exit("same_build.py: the names of the two folders must have one length")
    libraries = [root / LIBRARY for root in roots]
    names = {
        trace.relative_to(library).with_suffix("")
        for library in libraries
        for trace in library.rglob("*.trace")
        if trace.name.count(".") == 1
    }
    for name in sorted(names):
        module = ".".join(name.parts)
        result, detail = verdict(*(library / name for library in libraries), *roots, module in varied)
        print(result, f"{package}: {module}", " ".join(detail.split())[:SHOWN], sep="\t")


if __name__ == "__main__":
    main(*sys.argv[1:])
