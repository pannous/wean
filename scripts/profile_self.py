"""profile_self.py <sample.txt> <perf.map> [<function>…]: the self time of a /usr/bin/sample of a wasmtime run, by wasm
function. Reads the call graph of the thread that ran the guest (the one with wasm frames), takes each frame's self count
(its count less its children's), names a JIT address by the perf map's range, and prints `share% count name`, the
runtime's own frames (the GC above all) grouped as `wasmtime: <function>`. Idle threads are skipped. Each function named
after the two files is printed as `inclusive` with the share of the samples whose stack holds it (an outer match counts
once), then its callers, the most samples first.
/usr/bin/sample cuts a stack at 512 frames, so an outer function's inclusive share reads low on a deep run; self shares
and inner functions are right.
`profile_self.py --compare <before folder> <after folder>`: every function's share of the self samples, then of the
inclusive samples, in each run and the points it moved, the most grown first. Shares, never raw counts: a loaded machine
stretches a run's samples, not its instructions."""
import bisect, re, sys

TOP = 40
INCLUSIVE_TOP = 300
CALLERS_TOP = 8
FRAME = re.compile(r"^([ +!:|]*?)(\d+) (.*)$")
ADDRESS = re.compile(r"\[(0x[0-9a-f]+)\]\s*$")
THREAD = re.compile(r"^    \d+ Thread_")
GRAPH_ENDS = ("Total number in stack", "Sort by top of stack")
GUEST_MARK = "unknown binary"

def perf_map(path):
    entries = []
    for line in open(path, encoding="utf-8", errors="replace"):
        parts = line.rstrip("\n").split(" ", 2)
        if len(parts) == 3:
            entries.append((int(parts[0], 16), int(parts[1], 16), parts[2]))
    entries.sort()
    return [e[0] for e in entries], entries

def named(frame, starts, entries):
    found = ADDRESS.search(frame)
    if found and GUEST_MARK in frame:
        address = int(found.group(1), 16)
        at = bisect.bisect_right(starts, address) - 1
        if at >= 0 and address < entries[at][0] + entries[at][1]:
            return entries[at][2]
        return "wasm: unnamed"
    name = frame.split("  (in ")[0].strip()
    return "wasmtime: " + re.sub(r"^_R\w*?\d+(\w+)$", r"\1", name)[:90]

def guest_frames(sample, perf):
    """the call graph of the thread that ran the guest, read line by line, each frame (depth, count, name)"""
    starts, entries = perf_map(perf)
    frames, guest = [], False
    for line in open(sample, encoding="utf-8", errors="replace"):
        if line.startswith(GRAPH_ENDS) or (THREAD.match(line) and guest):
            break
        if THREAD.match(line):
            frames = []
            continue
        found = FRAME.match(line.rstrip("\n"))
        if found:
            guest = guest or GUEST_MARK in found.group(3)
            frames.append((len(found.group(1)), int(found.group(2)), named(found.group(3), starts, entries)))
    return frames if guest else []

def stacked(frames):
    """each frame with the indexes of the frames above it, outermost first"""
    stack = []
    for index, (depth, count, name) in enumerate(frames):
        while stack and frames[stack[-1]][0] >= depth:
            stack.pop()
        yield index, stack
        stack.append(index)

def self_totals(frames):
    """each function's self samples, and their total: a frame's count less its direct children's"""
    own = [count for _, count, _ in frames]
    for index, above in stacked(frames):
        if above:
            own[above[-1]] -= frames[index][1]
    totals = {}
    for (_, _, name), count in zip(frames, own):
        if count > 0:
            totals[name] = totals.get(name, 0) + count
    return totals, sum(totals.values())

def inclusive_counts(frames):
    """every function's inclusive samples, a function recursing into itself counted once per stack"""
    counts = {}
    for index, above in stacked(frames):
        depth, count, name = frames[index]
        if all(name != frames[at][2] for at in above):
            counts[name] = counts.get(name, 0) + count
    return counts

def callers(frames, word):
    """the samples each function calling a function named with the word spent in it"""
    counts = {}
    for index, above in stacked(frames):
        if word in frames[index][2] and above:
            caller = frames[above[-1]][2]
            counts[caller] = counts.get(caller, 0) + frames[index][1]
    return counts

def shown(counts, total, top, prefix=""):
    for name, count in sorted(counts.items(), key=lambda item: -item[1])[:top]:
        print(f"{prefix}{100 * count / total:5.1f}% {count:6d} {name}")

def main(sample, perf, wanted):
    frames = guest_frames(sample, perf)
    totals, total = self_totals(frames)
    shown(totals, total, TOP)
    print(f"total {total} samples")
    counts = inclusive_counts(frames)
    for word in wanted:
        print(f"inclusive {100 * sum(c for n, c in counts.items() if word in n) / total:5.1f}% {word}")
        shown(callers(frames, word), total, CALLERS_TOP, "  called by ")
    shown(counts, total, TOP, "inclusive ")

def share_moves(before, before_total, after, after_total, top):
    """each function's share in both runs and the points it moved, the most grown first"""
    share = lambda counts, total, name: 100 * counts.get(name, 0) / total
    names = set(before) | set(after)
    moved = {name: share(after, after_total, name) - share(before, before_total, name) for name in names}
    print(f"{'moved':>7} {'before%':>7} {'after%':>7}  function")
    for name in sorted(names, key=lambda name: -moved[name])[:top]:
        print(f"{moved[name]:+7.2f} {share(before, before_total, name):7.2f} {share(after, after_total, name):7.2f}  {name}")

def compare(before_folder, after_folder):
    runs = [guest_frames(f"{folder}/sample.txt", f"{folder}/perf.map") for folder in (before_folder, after_folder)]
    (before, before_total), (after, after_total) = [self_totals(frames) for frames in runs]
    print(f"samples: before {before_total}, after {after_total}; shares compared, the instruction counts tell the growth")
    share_moves(before, before_total, after, after_total, len(set(before) | set(after)))
    print("--- inclusive, the functions whose share of the stacks grew most")
    share_moves(inclusive_counts(runs[0]), before_total, inclusive_counts(runs[1]), after_total, INCLUSIVE_TOP)

if __name__ == "__main__":
    if sys.argv[1] == "--compare":
        compare(sys.argv[2], sys.argv[3])
    else:
        main(sys.argv[1], sys.argv[2], sys.argv[3:])
