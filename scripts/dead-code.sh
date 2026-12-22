#!/usr/bin/env bash
# scripts/dead-code.sh [<tree>] [<folder>…]: the top-level words of the compiler's source (wap/**/*.wap: functions,
# constants, classes, enums) that nothing reaches. Roots: every rule, the whole of compiler.wap, the words the types and
# kernel modules export (wap/types, wap/kernel), and every word written in lib, web, scripts or the native host (main.c). A word
# is reached when a reached definition's text names it; overloads share their name. Grep-level: a word built from a
# string or named only in a comment is missed, so verify each candidate (git grep -w) and the build before deleting.
# Prints "<file>:<line> <word> <lines>" for each dead definition in the folders given (default wap/), largest first.
set -euo pipefail
tree=$(cd "${1:-.}" && pwd)
shift || true
exec python3 -I - "$tree" "$@" <<'PYTHON'
import re, sys, subprocess, pathlib
ROOT_FOLDERS = ("wap/types/", "wap/kernel/")
ROOT_FILES = ("wap/compiler.wap",)
OUTSIDE_SOURCES = ("lib", "web", "scripts", "style.wap", "wap/extensions/native/*.c", "wap/extensions/native/*.awk", "wap/extensions/native/*.sh")
DEFINITION = re.compile(r"^(?:(?:class|enum|rule|type|trait)\s+)?([A-Za-z_][A-Za-z0-9_]*)\s*(?:\(|:=|:|<|\{)")
KEYWORDS = ("class", "enum", "rule", "type", "trait")
RULE = re.compile(r"^rule\b")
WORD = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")
# a string first, so `/*` inside one opens no comment
COMMENT = re.compile(r'("(?:[^"\\\n]|\\.)*")|/\*.*?\*/|#(?=[ \t\n])[^\n]*', re.S)
tree = pathlib.Path(sys.argv[1])
reported = tuple(folder.rstrip("/") + "/" for folder in sys.argv[2:]) or ("wap/",)

def tracked(*patterns):
    return subprocess.run(["git", "-C", str(tree), "-c", "core.quotepath=off", "ls-files", *patterns], capture_output=True, text=True, check=True).stdout.split()

def words(text):
    return set(WORD.findall(uncommented(text)))

def uncommented(text):
    """the text with its comments blanked, their lines kept"""
    return COMMENT.sub(lambda m: m.group(1) or "\n" * m.group().count("\n") or " ", text)

def definitions(path):
    """(word, first line, text, is rule) per top-level definition: a column-0 line up to the next one"""
    lines = uncommented((tree / path).read_text()).split("\n")
    heads = [i for i, line in enumerate(lines) if line[:1].isalpha() or line[:1] == "_"]
    for k, head in enumerate(heads):
        end = heads[k + 1] if k + 1 < len(heads) else len(lines)
        found = DEFINITION.match(lines[head])
        declared = found and (found.group(0)[0].islower() and lines[head].split()[0] in KEYWORDS or ":=" in lines[head] or ' from "' in lines[head])
        found = found if declared else None
        if lines[head].startswith("use "):
            continue
        if not found:  # a top-level statement runs when its module loads
            yield None, head + 1, "\n".join(lines[head:end]), True, end - head
            continue
        yield found.group(1), head + 1, "\n".join(lines[head:end]), bool(RULE.match(lines[head])), end - head

defined = {}  # word → [(path, line, text, size)]
roots = set()
for path in tracked("wap/*.wap", "wap/**/*.wap"):
    root_file = path.startswith(ROOT_FOLDERS) or path in ROOT_FILES
    for word, line, text, is_rule, size in definitions(path):
        if word:
            defined.setdefault(word, []).append((path, line, text, size))
        if root_file or is_rule:
            roots.add(word)
            roots |= words(text)
    if path in ROOT_FILES:
        roots |= words((tree / path).read_text())
for path in tracked(*OUTSIDE_SOURCES):
    try:
        roots |= words((tree / path).read_text())
    except (UnicodeDecodeError, IsADirectoryError):
        pass

reached, todo = set(), [w for w in roots if w in defined]
while todo:
    word = todo.pop()
    if word in reached:
        continue
    reached.add(word)
    for _, _, text, _ in defined[word]:
        todo += [w for w in words(text) if w in defined and w not in reached]

dead = [(size, path, line, word) for word, places in defined.items() if word not in reached
        for path, line, _, size in places if path.startswith(reported)]
for size, path, line, word in sorted(dead, reverse=True):
    print(f"{path}:{line} {word} {size}")
print(f"dead-code: {len(dead)} definitions, {sum(d[0] for d in dead)} lines", file=sys.stderr)
PYTHON
