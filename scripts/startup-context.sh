#!/bin/bash
# What a fresh session in a folder pays before its first word: the tokens of the first model call of a headless
# session, the instruction files it loads, and the skills it lists.
# usage: scripts/startup-context.sh [folder]   (default: this checkout)
set -euo pipefail
case "${1:-}" in -h|--help) sed -n '2,4p' "$0" | cut -c3-; exit 0;; -*) echo "unknown option $1 (try --help)" >&2; exit 2;; esac
PROBE_PROMPT="List every skill name you have, comma separated, nothing else"
folder=$(cd "${1:-$(dirname "$0")/..}" && pwd)
out=$(cd "$folder" && claude -p "$PROBE_PROMPT" --output-format json --max-turns 1 </dev/null 2>/dev/null)
python3 -c '
import json, sys
events = json.loads(sys.argv[1])
usage = next(e for e in events if e.get("type") == "assistant")["message"]["usage"]
total = sum(usage.get(k, 0) for k in ("input_tokens", "cache_creation_input_tokens", "cache_read_input_tokens"))
skills = next(e for e in events if e.get("type") == "result").get("result", "")
print(f"startup context: {total} tokens (headless; an interactive session adds its remote-control and listing parts)")
print(f"skills: {skills}")
' "$out"
memory="$HOME/.claude/projects/$(printf %s "$folder" | sed 's/[^A-Za-z0-9]/-/g')/memory/MEMORY.md"
dir=$folder
instruction_files=("$HOME/.claude/CLAUDE.md" "$memory")
while [ "$dir" != / ]; do instruction_files+=("$dir/CLAUDE.md"); dir=$(dirname "$dir"); done
for file in "${instruction_files[@]}"; do
  [ -f "$file" ] && printf '%6d chars (~%5d tokens)  %s\n' "$(wc -c <"$file")" $(($(wc -c <"$file") / 4)) "$file"
done
