#!/usr/bin/env python3
"""same_content.py <module> <other module>: whether two compilations of a module say the same.

Each argument is a path without its ending; the files are those with the endings `PARTS`, as many as
there are. Two files may say the same and yet differ in bytes: where one has an object once, the other may have it twice. The
number that keeps the names of a macro apart is left out too: for the kernel terms are one that differ in the names of bound
variables only, and it goes on with those of the first.
Exit: 0 the same content, 1 other content.
"""
import hashlib
import struct
import sys
from enum import IntEnum
from pathlib import Path

# the later files of a row may point into the earlier ones
PARTS = (".olean", ".olean.server", ".olean.private", ".ir.sig", ".ir")
BASE_AT, ROOT_AT, OBJECTS_AT = 80, 88, 96
OBJECT_HEADER, WORD = 8, 8
# where a text has its bytes, and the text before the number of a macro's name
TEXT_AT, HYGIENE = 32, b"_hyg\0"


class NameTag(IntEnum):
    """The constructors of Lean's `Name`."""

    TEXT = 1
    NUMBER = 2


class Tag(IntEnum):
    """The kinds of objects (lean/src/include/lean/lean.h); what lies below them is the number of a constructor."""

    CLOSURE = 245
    ARRAY = 246
    SCALAR_ARRAY = 248
    STRING = 249
    BIG_NUMBER = 250
    THUNK = 251
    TASK = 252
    REFERENCE = 253


def aligned(size: int) -> int:
    return (size + WORD - 1) // WORD * WORD


def shape(data: bytes, at: int) -> tuple[int, int, int]:
    """Where the pointers of the object at `at` begin, how many they are, and where the object ends."""
    said, fields, tag = struct.unpack_from("<HBB", data, at + 4)
    first = at + OBJECT_HEADER
    size = struct.unpack_from("<Q", data, first)[0]
    if tag < Tag.CLOSURE:
        return first, fields, at + said
    match Tag(tag):
        case Tag.ARRAY:
            return at + 24, size, at + 24 + size * WORD
        case Tag.SCALAR_ARRAY:
            return first, 0, at + 24 + size * fields
        case Tag.STRING:
            return first, 0, at + TEXT_AT + size
        case Tag.BIG_NUMBER:
            limbs = abs(struct.unpack_from("<i", data, at + 12)[0])
            return at + 16, 1, at + 24 + limbs * WORD
        case Tag.THUNK | Tag.TASK:
            return first, 2, first + 2 * WORD
        case Tag.REFERENCE:
            return first, 1, first + WORD
    raise ValueError(f"an object of kind {tag} at {at}")


def content(module: str) -> list[bytes]:
    """For each file of a module a hash of all that hangs on its root, however it is shared."""
    known: dict[int, bytes] = {}
    hygiene: set[int] = set()  # the texts, then the names that end in one
    roots = []

    def meaning(word: int) -> bytes:
        return b"number %d" % word if word & 1 or word == 0 else known[word]

    for part in PARTS:
        path = Path(module + part)
        if not path.exists():
            continue
        data = path.read_bytes()
        base = struct.unpack_from("<Q", data, BASE_AT)[0]
        at = OBJECTS_AT
        while at < len(data):
            first, count, stop = shape(data, at)
            tag = data[at + 7]
            words = struct.unpack_from(f"<{count}Q", data, first)
            scalars = data[first + count * WORD : stop]
            if tag == Tag.BIG_NUMBER:  # its pointer leads to its own limbs
                words = ()
            elif tag == Tag.STRING and data[at + TEXT_AT : stop] == HYGIENE:
                hygiene.add(base + at)
            elif tag == NameTag.TEXT and count == 2 and words[1] in hygiene:
                hygiene.add(base + at)
            elif tag == NameTag.NUMBER and count == 2 and words[0] in hygiene:
                words, scalars = words[:1], b""
            said = hashlib.blake2b(data[at + 4 : first], digest_size=16)
            for word in words:
                said.update(meaning(word) + b";")
            said.update(scalars)
            known[base + at] = said.digest()
            at = aligned(stop)
        roots.append(meaning(struct.unpack_from("<Q", data, ROOT_AT)[0]))
    return roots


if __name__ == "__main__":
    ours, theirs = (content(module) for module in sys.argv[1:3])
    sys.exit(ours != theirs)
