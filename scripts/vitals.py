#!/usr/bin/env python3
"""wap vitals: wap's size, road to self-build, tests, speed, pace and board, one page, built from this checkout.

scripts/vitals.py [--out <page.html>] [--data <folder>] [--help]
Reads wap's git history (origin/main of this checkout), its GitHub board and pushes, the cloud suite's census and test
summaries committed on main, the coverage summary of scripts/coverage.sh, and runs the native wap for hello and
self-compile costs. What a run measured is kept between runs in the data folder (default data/vitals under the checkout):
cards.jsonl (the board's columns per snapshot), snapshots.jsonl (census, hello, size, tests, coverage: a line each),
sizes.json (wap's lines at each commit that changed wap/, a commit never changes, so each is counted once). The page is
data/vitals/wap-vitals.html, built from scripts/vitals.html; the supervisor republishes it to the artifact
https://claude.ai/code/artifact/8b33d965-01c9-4a3b-9f75-d4597da4804e.
"""
import argparse, collections, contextlib, datetime, glob, json, os, re, shutil, subprocess, sys

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEMPLATE = os.path.join(REPO, "scripts/vitals.html")
DEFAULT_DATA = os.path.join(REPO, "data/vitals")
PAGE_NAME = "wap-vitals.html"
GITHUB_REPO = "pannous/wap"
PUSHES_SINCE = "2026-11-20"  # wap's own repository began
BOARD_CARD = "https://github.com/users/pannous/projects/10?pane=issue&itemId=%s"
SNAPSHOT_EVERY = datetime.timedelta(minutes=25)  # a board snapshot each vitals round (every 30 min)
RECENTLY_DONE = 8
RECENT_COMMITS = 12  # the newest commits of work shown under "Recently"
TOOL_BRANCHES = ("cloud-", "land-cloud-", "suite-running", "HEAD")  # origin branches of the test machinery, not work
CLOUD_NEW_REDS = re.compile(r"^## Newly failing[^(\n]*\((\d+)\)", re.M)  # a cloud report's count of newly failing lines
GRAPHQL_NODES = 100  # ids GitHub's nodes query takes at once
JOB_SLOT = os.path.join(REPO, "scripts/job-slot.sh")  # every measuring run of the native wap goes through a job slot

# a stage is a folder of wap/core/ or of wap/, by the name it has now (RENAMED); the files beside them are "other"
RENAMED = {"preload": "types"}
OTHER = "other"  # compiler.wap, nodes.wap and wap/core/*.wap
LINE_LIMIT = 300  # a wap file past it is split (wap's long-file guardrail)
# a layer is a folder of wap/ (core, kernel, types, extensions …): its nodes (comments count nothing) beside its code
# lines and its comment or blank lines
COMMENT_STARTS = (b"#", b"//")
SIZE_MEASURE = "scripts/wap-size.warp"  # wap's own measure: each file's nodes, Meta excluded
CENSUS_FILE = "test/census.txt"  # the cloud suite's census: scripts/wap-census.warp's lines, then a `ratchet:` line and the ratchet's output
RATCHET_MARK = "ratchet:"
TESTS_RESULTS = "test/results.txt"  # the run of all tests, which only the cloud routine makes
COVERAGE_FILE = "data/wap-tests/coverage.txt"  # scripts/coverage.sh, run hourly by cron
MEASURED_BY = "native wap"
CENSUS_MEASURED_BY = "cloud suite"
BLOCKERS = 8  # most frequent refusals kept per census
HELLO_SOURCE = 'print "Hello"\n'
HELLO_RUNS = 3  # the cheapest of these runs counts: instructions and wall time only ever gain from the machine's load
# hello by the native wap as people run it (the install beside the binary): its first run after a change apart, then the
# cheapest of HELLO_RUNS warm runs
NATIVE = os.path.expanduser("~/dev/bin/wap")
NATIVE_KEPT = os.path.expanduser("~/dev/bin/wap-seed/program-*.cwasm")  # the machine code it keeps of each program
COMPILE_HEAP = ["--heap-mb", "4096"]  # the heap every compile of wap itself runs in (scripts/lib/wap-beside.sh WAP_COMPILE_HEAP)
NO_WINDOW = "--no-window"
# the built files wap/compiler.wap embeds: empty in an extracted tip, as test/wap/compile.sh starts it, so the compiler's
# source reads and compiles its sources instead
WALKED_MARK = "walked: "
# the S7 meters the compiler prints with --stage-costs (wap/core/stage.wap): nodes the kernel's reading walked for want of
# a term, terms held_term turned down that should exist, terms holding a waiting part that read to none, and terms of
# functions changing a value in place; the S7 finish line is walked and rejected at 0
METERS = ["walked", "rejected", "empty roots", "by effect"]
METER_LINE = {meter: re.compile(rf"^{meter}: (\d+)$", re.MULTILINE) for meter in METERS}
# a landing's merge message: --walked of its base and of its merge, `vitals walked <base> -> <merge>, rejected <base> -> <merge>, empty roots <base> -> <merge>, by effect <base> -> <merge>`
LANDED_METER = {meter: re.compile(rf"\b{meter} (\d+) *-> *(\d+)") for meter in METERS}
LANDED_WALKED = re.compile(r"vitals walked (\d+) *-> *(\d+)")
STAGE_COSTS = "--stage-costs"
STAGE_SOURCE = "wap/core/stage.wap"  # where the compiler prints the meter: a tip without its line has no meter
BUILT_EMPTY = ["wap/warm.packed", "wap/types.wasm"]
TEST_LINE = re.compile(r"(\d+) ✓, (\d+) ✗")
COVERAGE_LINE = re.compile(r"^coverage: lib modules (\d+)/(\d+), samples (\d+)/(\d+) at (\w+) (.+)$", re.MULTILINE)
CENSUS_LINE = re.compile(r"(\d+) statements, (\d+) lowered, (\d+) bound(?:, typed: (\w+), emitted: (\w+))?")  # a preload file has no typed/emitted: it is typed by function
CENSUS_TOTAL = re.compile(r"(\d+) of (\d+) files typed whole, (\d+) of (\d+) functions typed")
REFUSAL_POSITION = re.compile(r"^\S+ line \d+:\d+: ")  # the file and place a refusal names, which differ per use


def git(*args):
    # errors="replace": a file may hold raw bytes
    return subprocess.run(["git", "-C", REPO, *args], capture_output=True, text=True, errors="replace", check=True).stdout


def parsed_json(output):
    """The value a tool printed as JSON, or None where it printed something else."""
    try:
        return json.loads(output)
    except json.JSONDecodeError:
        return None


class Vitals:
    def __init__(self, data_folder, out):
        self.data = data_folder
        self.out = out
        self.cards_path = os.path.join(data_folder, "cards.jsonl")
        self.snapshots_path = os.path.join(data_folder, "snapshots.jsonl")
        self.sizes_path = os.path.join(data_folder, "sizes.json")
        # extracted tip, by its real path, as a module's WASI follows no link (data/ may be one, to a scratch volume)
        self.tree = os.path.join(os.path.realpath(data_folder), "tree")
        self.tip = git("rev-parse", "origin/main").strip()  # read once: a fetch during the run must not mix two tips

    # ---- kept state

    def read_lines(self, path):
        if not os.path.exists(path):
            return []
        with open(path) as kept:
            return [json.loads(line) for line in kept if line.strip()]

    def append_line(self, path, snapshot):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "a") as kept:
            kept.write(json.dumps(snapshot) + "\n")

    def snapshots(self):
        return self.read_lines(self.snapshots_path)

    def keep(self, snapshot):
        self.append_line(self.snapshots_path, snapshot)

    # ---- git

    def landed_walked(self):
        """the S7 meters of each landing whose merge message gives them (`vitals walked <base> -> <merge>, rejected <base> -> <merge>, empty roots <base> -> <merge>, by effect <base> -> <merge>`, two --walked runs
        of the landing's own check): one snapshot per merge on main, so the trend needs no run of its own"""
        merges = git("log", "--first-parent", "--merges", "--format=%h%x09%cd%x09%B%x00", "--abbrev=10", "--date=iso-strict", self.tip)
        for merge in merges.split("\0"):
            commit, _, rest = merge.strip().partition("\t")
            time, _, message = rest.partition("\t")
            if LANDED_WALKED.search(message):
                meters = {meter: int(match[2]) for meter in METERS if (match := LANDED_METER[meter].search(message))}
                yield {"kind": "walked", "time": time[:16].replace("T", " "), "commit": commit, **meters}

    def commit_date(self, revision):
        return git("log", "-1", "--format=%cd", "--date=iso-strict", revision).strip()[:16].replace("T", " ")

    def last_commit_of(self, path):
        return git("log", "-1", "--format=%h", "--abbrev=10", self.tip, "--", path).strip()

    def wap_tree(self, revision=None):
        """wap/'s tree at a revision: a census or hello is due when it changed"""
        return git("rev-parse", f"{revision or self.tip}:wap").strip()[:12]

    def file_contents(self, commit, classify):
        """(path, content) of each file of <commit> that <classify> names a stage of"""
        wanted = [f for f in git("ls-tree", "-r", "--name-only", commit).splitlines() if classify(f)]
        blob = subprocess.run(["git", "-C", REPO, "cat-file", "--batch"], capture_output=True, check=True,
                              input="".join(f"{commit}:{f}\n" for f in wanted).encode()).stdout
        position = 0
        for f in wanted:
            header_end = blob.index(b"\n", position)
            size = int(blob[position:header_end].split()[-1])
            yield f, blob[header_end + 1:header_end + 1 + size]
            position = header_end + 2 + size

    # ---- size

    @staticmethod
    def line_count(content):
        """as git's numstat counts them: a last line without its newline is a line"""
        return content.count(b"\n") + (not content.endswith(b"\n") and bool(content))

    @staticmethod
    def folder(within):
        """the folder a path within wap/ starts with, by its name now, or OTHER for a file beside the folders"""
        name, _, rest = within.partition("/")
        return RENAMED.get(name, name) if rest else OTHER

    def stage(self, path):
        """the stage folder of a wap/ file: a folder of wap/core/ or of wap/"""
        return self.folder(path.removeprefix("wap/").removeprefix("core/"))

    def layer(self, path):
        """the layer of a wap/ file: its folder of wap/"""
        return self.folder(path.removeprefix("wap/"))

    @staticmethod
    def comment_or_blank_lines(content):
        return sum(1 for line in content.splitlines() if not line.strip() or line.lstrip().startswith(COMMENT_STARTS))

    def size_at(self, sha):
        """wap's lines at a commit: total, per stage, per layer [code, comment or blank] and the files over LINE_LIMIT"""
        classify = lambda path: path.endswith(".wap") and path.startswith("wap/") and self.stage(path)
        stages, layers, files = collections.Counter(), {}, []
        for path, content in self.file_contents(sha, classify):
            lines, commented, layer = self.line_count(content), self.comment_or_blank_lines(content), layers.setdefault(self.layer(path), [0, 0])
            files.append((path, lines))
            stages[classify(path)] += lines
            layer[0] += lines - commented
            layer[1] += commented
        over = sorted(([path, lines] for path, lines in files if lines > LINE_LIMIT), key=lambda file: -file[1])
        return sum(stages.values()), dict(stages), layers, over

    def commits_of_wap(self):
        """each commit of main that changed wap/, oldest first: [sha, date]"""
        return [line.split() for line in git("log", "--first-parent", "--reverse", "--format=%H %ad", "--date=iso-strict", self.tip, "--", "wap").splitlines()]

    def sizes(self):
        """[date, commit, total, lines per stage, files over the limit then, [code lines, comment or blank lines] per layer]
        at each commit of main that changed wap/, and the files over the limit at the tip, [path, lines]. Rows kept in
        sizes.json (a commit never changes) are not counted again; the kept ones before wap's own repository began were
        counted in warp's history."""
        kept = json.load(open(self.sizes_path)) if os.path.exists(self.sizes_path) else []
        known = {row[1] for row in kept}
        for sha, date in self.commits_of_wap():
            if sha[:10] not in known:
                total, stages, layers, over = self.size_at(sha)
                kept.append([date[:16].replace("T", " "), sha[:10], total, stages, len(over), layers])
        with open(self.sizes_path + ".new", "w") as file:
            json.dump(kept, file, separators=(",", ":"))
        os.replace(self.sizes_path + ".new", self.sizes_path)
        return kept, self.size_at(self.tip)[3]

    def folders(self, sizes, field, weight=lambda lines: lines):
        """the folders a field of the sizes names (stages, layers), the largest at the tip first, "other" last"""
        named = {name for row in sizes for name in row[field]} - {OTHER}
        return sorted(named, key=lambda name: -weight(sizes[-1][field][name]) if name in sizes[-1][field] else 0) + [OTHER]

    # ---- measures by the native wap

    def extracted(self):
        """the tip, extracted whole and fresh into the tree folder; its data/ is kept"""
        os.makedirs(self.tree, exist_ok=True)
        for name in os.listdir(self.tree):
            if name != "data":
                path = os.path.join(self.tree, name)
                shutil.rmtree(path) if os.path.isdir(path) and not os.path.islink(path) else os.remove(path)
        subprocess.run(f"git -C {REPO} archive {self.tip} | tar -x -C {self.tree}", shell=True, check=True)
        for built in BUILT_EMPTY:
            open(os.path.join(self.tree, built), "w").close()

    def cheapest_cost(self, arguments, said, runs_count=HELLO_RUNS, cwd=None):
        """The cheapest of <runs_count> runs of the native wap on <arguments>: 10^9 instructions retired and wall seconds, by
        /usr/bin/time -l; None when its output doesn't say `said`."""
        runs = []
        for _ in range(runs_count):
            run = subprocess.run([JOB_SLOT, "--measure", "/usr/bin/time", "-l", NATIVE, NO_WINDOW, *arguments], capture_output=True, text=True, cwd=cwd or self.tree)
            instructions, seconds = re.search(r"(\d+)\s+instructions retired", run.stderr), re.search(r"([\d.]+) real", run.stderr)
            if said not in run.stdout or not instructions or not seconds:
                print(f"vitals: wap {' '.join(arguments)} failed: {(run.stdout + run.stderr).strip()[-200:]}", file=sys.stderr)
                return None
            runs.append((int(instructions.group(1)) / 1e9, float(seconds.group(1))))
        return min(r[0] for r in runs), min(r[1] for r in runs)

    @contextlib.contextmanager
    def fresh_compiler(self):
        """the tip's wap/compiler.wap as a copy made unique, so that no machine code the native wap kept from an earlier
        run (kept by the file's own text, blind to the files it reads) stands in for this tip's compiler; the copy and
        its machine code are removed after"""
        copy = os.path.join(self.tree, "wap/compiler-measured.wap")
        with open(copy, "w") as measured:
            measured.write(open(os.path.join(self.tree, "wap/compiler.wap")).read() + f"# measured {datetime.datetime.now().isoformat()}\n")
        before = set(glob.glob(NATIVE_KEPT))
        try:
            yield copy
        finally:
            for path in [copy, *(set(glob.glob(NATIVE_KEPT)) - before)]:
                os.remove(path)

    def self_compiled(self):
        """One compile of wap's compiler by the native wap, [10^9 instructions, seconds], from a fresh copy (the compiled
        compiler then runs without arguments and refuses: that run is part of the count, its status not)."""
        with self.fresh_compiler() as copy:
            return self.cheapest_cost([*COMPILE_HEAP, copy], "", 1)

    def compiles_itself(self):
        """The tip's compiler compiles itself: {"walked": …, "rejected": …} the S7 meters of that compile (METERS), each
        left out where the tip's compiler has no meter, "not measured", never 0); None, said, where the
        compile fails or a tip with the meter printed no `walked:` line. The module it writes is not run: a compiler runs
        only in a folder holding its library (scripts/lib/wap-beside.sh), and the hello runs check the native wap's."""
        compiler = os.path.join(self.tree, "wap/compiler.wap")
        itself = os.path.join(self.tree, "compiler-measured.wasm")
        with self.fresh_compiler() as copy:
            built = subprocess.run([JOB_SLOT, NATIVE, NO_WINDOW, *COMPILE_HEAP, copy, compiler, itself, STAGE_COSTS], capture_output=True, text=True, cwd=self.tree)
        written = os.path.exists(itself)
        if written:
            os.remove(itself)
        said = (built.stdout + built.stderr).strip()
        if built.returncode != 0 or not written:
            print(f"vitals: the tip's compiler does not compile itself: {said[-300:]}", file=sys.stderr)
            return None
        if measured := {meter: int(match[1]) for meter in METERS if (match := METER_LINE[meter].search(said))}:
            return measured
        if WALKED_MARK in open(os.path.join(self.tree, STAGE_SOURCE)).read():
            print(f"vitals: the tip's compiler has the S7 meter but printed no `walked:` line with {STAGE_COSTS}: {said[-300:]}", file=sys.stderr)
            return None
        return {}

    def print_walked(self, revision):
        """prints each meter's `<meter>: N` (METERS) for <revision>, extracted into its own folder (a page run's tree stays); 1 when not measured"""
        try:
            self.tip = git("rev-parse", "--verify", f"{revision}^{{commit}}").strip()
        except subprocess.CalledProcessError:
            print(f"vitals: {revision} names no commit", file=sys.stderr)
            return 2
        self.tree = os.path.join(os.path.dirname(self.tree), "walked-tree")
        self.extracted()
        measured = self.compiles_itself() or {}
        for meter in METERS:
            if meter in measured:
                print(f"{meter}: {measured[meter]}")
        return 0 if "walked" in measured else 1

    def costs(self):
        """What wap costs by the native wap, [10^9 instructions, seconds], None where a run failed: hello, its first run after
        a change and its cheapest warm run; wap compiling its own compiler (the self-compile); and the S7 meter of the
        tip's compiler compiling itself, the run that checks it still compiles."""
        source = os.path.join(self.tree, "hello.wap")
        with open(source, "w") as hello:
            hello.write(HELLO_SOURCE)
        builds = [self.self_compiled() for _ in range(HELLO_RUNS)]
        itself = self.compiles_itself()
        first = self.cheapest_cost([source], "Hello", 1)
        warm = first and self.cheapest_cost([source], "Hello")
        if None in (*builds, itself, first, warm):
            return None
        costed = lambda cost: [round(cost[0], 3), round(cost[1], 3)]
        build = [min(b[0] for b in builds), min(b[1] for b in builds)]
        return {"by": MEASURED_BY, "native_build": costed(build), "native_hello_first": costed(first), "native_hello": costed(warm), **itself}

    def nodes_in(self, measured):
        """the nodes per layer ({"nodes": …}) of each wap/*.wap file of <measured>, by the native wap running the tip's
        SIZE_MEASURE (it reads old sources too); None when it fails, its error printed"""
        files = sorted(os.path.relpath(path, measured) for path in glob.glob(os.path.join(measured, "wap/**/*.wap"), recursive=True))
        run = subprocess.run([NATIVE, NO_WINDOW, os.path.join(self.tree, SIZE_MEASURE), *files], capture_output=True, text=True, cwd=measured)
        if run.returncode != 0:
            print(f"vitals: {SIZE_MEASURE} failed in {measured}: {(run.stdout + run.stderr).strip()[-300:]}", file=sys.stderr)
            return None
        nodes = collections.Counter()
        for path, count in (line.split("\t") for line in run.stdout.splitlines() if line.startswith("wap/")):
            nodes[self.layer(path)] += int(count)
        return {"nodes": dict(nodes)}

    def nodes_history(self):
        """the nodes per layer of each commit that changed wap/ and has no size snapshot, by the tip's measure, each appended
        as it is measured: once, so node and line trends cover the same span. A commit whose files the measure fails on is
        kept with nodes null (its error printed), never measured again."""
        measured, past = {s["commit"] for s in self.snapshots() if s["kind"] == "size"}, os.path.join(self.tree, "data/past")
        for sha, date in self.commits_of_wap():
            if sha[:10] in measured:
                continue
            shutil.rmtree(past, ignore_errors=True)
            os.makedirs(past)
            subprocess.run(f"git -C {REPO} archive {sha} wap | tar -x -C {past}", shell=True, check=True)
            self.keep({"kind": "size", "time": date[:16].replace("T", " "), "commit": sha[:10], "nodes": (self.nodes_in(past) or {}).get("nodes")})

    # ---- summaries committed on main

    def census(self):
        """The newest census, parsed from main's CENSUS_FILE (the cloud suite's, committed beside the test results): the
        lines before the ratchet's, summed as the census prints them: statements, lowered, bound, files typed whole and
        emitted, functions typed, and the BLOCKERS most frequent refusals [stage, message, count]; at the commit that
        last wrote the file. None, said, when main holds none or it holds no total line."""
        commit = self.last_commit_of(CENSUS_FILE)
        lines = git("show", f"{self.tip}:{CENSUS_FILE}").splitlines() if commit else []
        sums, blockers = collections.Counter(missing=0), collections.Counter()
        for line in lines:
            if line.startswith(RATCHET_MARK):
                break
            stage, _, message = line.partition("\t")
            if stage == "ok" and (match := CENSUS_LINE.search(message)):
                statements, lowered, bound, _, emitted = match.groups()
                sums.update(statements=int(statements), lowered=int(lowered), bound=int(bound), emitted=emitted == "yes")
            elif stage == "total" and (match := CENSUS_TOTAL.search(message)):
                sums.update(typed=int(match[1]), files=int(match[2]), functions_typed=int(match[3]), functions=int(match[4]))
            elif stage in ("read", "declare", "lower", "bind", "type", "emit"):
                blockers[stage, REFUSAL_POSITION.sub("", message)] += 1
        if not sums["files"]:
            print(f"vitals: wap's main holds no census with a total line in {CENSUS_FILE} (the cloud suite commits it after the tests): "
                  "the road to self-build keeps its last census", file=sys.stderr)
            return None
        return {"kind": "census", "time": self.commit_date(commit), "commit": commit, "tree": self.wap_tree(commit), **sums, "by": CENSUS_MEASURED_BY,
                "timed_out": [], "blockers": [[stage, message, count] for (stage, message), count in blockers.most_common(BLOCKERS)]}

    def tests_run(self):
        """the newest run of all wap's tests, from main's TESTS_RESULTS: its counts, at the commit that wrote them;
        None, said, when main holds no summary"""
        commit = self.last_commit_of(TESTS_RESULTS)
        lines = git("show", f"{self.tip}:{TESTS_RESULTS}").splitlines() if commit else []
        if not (lines and (match := TEST_LINE.search(lines[-1]))):
            print(f"vitals: wap's main holds no summary of a run of all tests in {TESTS_RESULTS}: the wap tests panel keeps its last count", file=sys.stderr)
            return None
        return {"kind": "tests", "time": self.commit_date(commit), "commit": commit, "passed": int(match[1]), "failed": int(match[2])}

    def coverage(self):
        """the newest coverage of the library and the samples (COVERAGE_FILE); None, said, when there is none"""
        path = os.path.join(REPO, COVERAGE_FILE)
        match = os.path.exists(path) and COVERAGE_LINE.search(open(path, errors="replace").read())
        if not match:
            print(f"vitals: no coverage summary in {path} (scripts/coverage.sh): the coverage panels keep their last counts", file=sys.stderr)
            return None
        modules, module_count, samples, sample_count = map(int, match.groups()[:4])
        return {"kind": "coverage", "time": match[6], "commit": match[5], "modules": modules, "module_count": module_count, "samples": samples, "sample_count": sample_count}

    def road(self):
        """the snapshots and whether main holds no census: the newest census, hello and the nodes per layer measured here
        when wap/ changed since their last snapshot, and the newest test and coverage summaries."""
        snapshots, tree = self.snapshots(), self.wap_tree()
        census = self.census()
        if census and not any(s["kind"] == "census" and s["commit"] == census["commit"] for s in snapshots):
            snapshots.append(census)
            self.keep(census)
        measures = {"hello": self.costs, "size": lambda: self.nodes_in(self.tree)}  # each measured in one extracted tip when wap/ changed
        due = [kind for kind in measures if not any(s["kind"] == kind and s.get("tree") == tree for s in snapshots)]
        if due:
            self.extracted()
        for kind in due:
            if measured := measures[kind]():
                snapshots.append({"kind": kind, "time": self.commit_date(self.tip), "commit": self.tip[:10], "tree": tree, **measured})
                self.keep(snapshots[-1])
        if due:
            self.nodes_history()
        for landed in self.landed_walked():
            if not any(s.get("walked") is not None and s["commit"] == landed["commit"] for s in snapshots):
                snapshots.append(landed)
                self.keep(landed)
        for snapshot in (self.tests_run(), self.coverage()):
            if snapshot and not any(s["kind"] == snapshot["kind"] and s["time"] == snapshot["time"] for s in snapshots):
                snapshots.append(snapshot)
                self.keep(snapshot)
        return snapshots, census is None

    def recent(self):
        """What wap achieved lately: its newest commits of work on main [sha, time, subject]."""
        return {"commits": [line.split("\t") for line in git("log", "--no-merges", f"-{RECENT_COMMITS}", "--format=%h%x09%ad%x09%s",
                                                              "--date=format:%m-%d %H:%M", self.tip).splitlines()]}

    def branches(self):
        """Work not on main yet: each origin branch with its commits not on main by hash [sha, time, subject, landed: the same change is on main] and its cloud report's
        verdict (newly failing count, "pending" while a run holds its claim, else none)."""
        names = [ref.removeprefix("origin/") for ref in git("for-each-ref", "--format=%(refname:short)", "refs/remotes/origin").split()]
        work = []
        for name in names:
            if name == "origin" or name == "main" or name.startswith(TOOL_BRANCHES):
                continue
            commits = [line.split("\t") for line in git("log", "--no-merges", "--format=%h%x09%ad%x09%s", "--date=format:%m-%d %H:%M",
                                                         f"{self.tip}..origin/{name}").splitlines()]
            if not commits:
                continue
            landed = {line.split()[1][:len(commits[0][0])] for line in git("cherry", self.tip, f"origin/{name}").splitlines() if line.startswith("-")}
            commits = [commit + [commit[0] in landed] for commit in commits]
            report = subprocess.run(["git", "-C", REPO, "show", f"origin/cloud-results/land-cloud-{name}:report.md"], capture_output=True, text=True)
            found = CLOUD_NEW_REDS.search(report.stdout) if report.returncode == 0 else None
            cloud = (found.group(1) + " new reds" if found else "report") if report.returncode == 0 else \
                ("pending" if f"cloud-claim/land-cloud-{name}" in names else "")
            work.append({"name": name, "cloud": cloud, "commits": commits})
        return sorted(work, key=lambda branch: branch["commits"][0][1], reverse=True)

    # ---- GitHub: pushes and the board

    def pushes(self):
        """The pushes to main since PUSHES_SINCE, from GitHub's activity record of the branch, newest first: each one's local
        hour and the commits it brought (main's tip before and after it). git can't tell: a branch merged with main and
        pushed fast-forward puts main's own history on its second parent."""
        pushes, url = [], f"repos/{GITHUB_REPO}/activity?ref=refs/heads/main&activity_type=push&per_page=100"
        while url:
            response = subprocess.run(["gh", "api", "-i", url], capture_output=True, text=True, check=True).stdout
            head, body = response.split("\r\n\r\n" if "\r\n\r\n" in response else "\n\n", 1)
            events = [(datetime.datetime.fromisoformat(event["timestamp"].replace("Z", "+00:00")).astimezone()
                       .strftime("%Y-%m-%d %H"), event["before"], event["after"]) for event in json.loads(body)]
            pushes += [push for push in events if push[0] >= PUSHES_SINCE]
            following = re.search(r'<https://api\.github\.com/([^>]+)>; rel="next"', head)
            url = following.group(1) if following and events and min(push[0] for push in events) >= PUSHES_SINCE else None
        return pushes

    @staticmethod
    def commits_brought(before, after):
        """How many commits of work a push brought to main, merges left out; 0 where main's history lacks either tip, a
        force push's lost one."""
        counted = subprocess.run(["git", "-C", REPO, "rev-list", "--count", "--no-merges", f"{before}..{after}"], capture_output=True, text=True)
        return int(counted.stdout) if counted.returncode == 0 else 0

    def pace(self):
        """Pushes to main and the commits they brought, per hour of the push, every hour since the first: both on one
        clock, so a commit made on a branch at 10 and landed at 16 counts at 16."""
        pushes_per_hour, commits_per_hour = collections.Counter(), collections.Counter()
        for hour, before, after in self.pushes():
            pushes_per_hour[hour] += 1
            commits_per_hour[hour] += self.commits_brought(before, after)
        first = datetime.datetime.strptime(min(pushes_per_hour), "%Y-%m-%d %H")
        hours = []
        while (label := first.strftime("%Y-%m-%d %H")) <= max(pushes_per_hour):
            hours.append([label, pushes_per_hour[label], commits_per_hour[label]])
            first += datetime.timedelta(hours=1)
        return hours

    def board_news(self, cards):
        """The board's news: the RECENTLY_DONE newest Done cards and the RECENTLY_DONE newest cards not done, each [when,
        key, title, link on the board, column]; when is the move to Done, or the card's creation."""
        items = {}
        for start in range(0, len(cards), GRAPHQL_NODES):
            ids = json.dumps([card["id"] for card in cards[start:start + GRAPHQL_NODES]])
            items.update((node["id"], node) for node in json.loads(subprocess.run(
                ["gh", "api", "graphql", "-f", "query=query { nodes(ids: %s) { ... on ProjectV2Item { id databaseId "
                 "createdAt } } }" % ids], capture_output=True, text=True, check=True).stdout)["data"]["nodes"] if node)
        local = lambda t: datetime.datetime.fromisoformat(t.replace("Z", "+00:00")).astimezone().strftime("%Y-%m-%d %H:%M")
        news = lambda chosen, when: [[local(when(card)), card["key"], card["title"], BOARD_CARD % items[card["id"]]["databaseId"],
                                      card["column"]] for card in chosen]
        newest = lambda chosen, when: sorted(chosen, key=when)[-RECENTLY_DONE:][::-1]
        known = [card for card in cards if card["id"] in items]
        created = lambda card: items[card["id"]]["createdAt"]
        return {"done": news(newest([c for c in known if c["column"] == "Done"], lambda c: c["column_since"]), lambda c: c["column_since"]),
                "new": news(newest([c for c in known if c["column"] != "Done"], created), created)}

    @staticmethod
    def board_columns():
        """the board's columns in order and their old names (aliases), as the todo tool names them: its one source"""
        return json.loads(subprocess.run(["todo", "columns", "--json"], capture_output=True, text=True, check=True, cwd=REPO).stdout)

    def card_counts(self):
        """The board's cards per column, one snapshot per SNAPSHOT_EVERY kept in cards.jsonl (todo list costs GraphQL quota).
        Returns them and, when the listing failed, {"time", "error"}: the page then marks the board section stale."""
        snapshots, failure = self.read_lines(self.cards_path), None
        now = datetime.datetime.now()
        if not snapshots or now - datetime.datetime.fromisoformat(snapshots[-1]["time"]) > SNAPSHOT_EVERY:
            listing = subprocess.run(["todo", "list", "--json"], capture_output=True, text=True, cwd=REPO)
            cards = parsed_json(listing.stdout) if listing.returncode == 0 else None
            if cards is not None:
                counts = collections.Counter(card["column"] for card in cards)
                snapshots.append({"time": now.isoformat(timespec="minutes"), "columns": dict(counts), **self.board_news(cards)})
                self.append_line(self.cards_path, snapshots[-1])
            else:
                error = f"todo list gave exit {listing.returncode}, {len(listing.stdout)} bytes of output, not a JSON listing ({listing.stdout.strip()[:100]!r}); its stderr: " + (listing.stderr.strip()[-300:] or "(empty)")
                failure = {"time": now.isoformat(timespec="minutes"), "error": error}
                print(f"vitals: {error}; the board section shows the last snapshot, marked stale", file=sys.stderr)
        return snapshots, failure

    # ---- the page

    def page(self):
        os.makedirs(self.data, exist_ok=True)
        cards, cards_failure = self.card_counts()
        sizes, over = self.sizes()
        snapshots, census_missing = self.road()
        data = {"board_columns": self.board_columns(), "cards": cards, "cards_failure": cards_failure, "sizes": sizes, "over": over, "limit": LINE_LIMIT,
                "stages": self.folders(sizes, 3), "layers": self.folders(sizes, 5, sum), "snapshots": snapshots,
                "census_missing": census_missing, "recent": self.recent(), "branches": self.branches(), "pace": self.pace(),
                "own_commits": git("log", "--format=%h", "--abbrev=10", self.tip).split(),
                "tip": git("log", "-1", "--format=%h%x09%s%x09%ad", "--date=format:%Y-%m-%d %H:%M", self.tip).strip().split("\t"),
                "generated": datetime.datetime.now().strftime("%Y-%m-%d %H:%M")}
        with open(TEMPLATE) as template:
            filled = template.read().replace("__DATA__", json.dumps(data, separators=(",", ":")).replace("</", "<\\/"))
        with open(self.out, "w") as page:
            page.write(filled)
        latest = sizes[-1]
        print(f"wap {latest[2]} lines in {len(sizes)} commits, {len([s for s in snapshots if s['kind'] == 'census'])} censuses, "
              f"{len(cards)} board snapshots: {self.out}")


def main():
    parser = argparse.ArgumentParser(description="wap's vitals page: size, self-build, tests, speed, pace and board, built from this checkout (see the head of this file)")
    parser.add_argument("--data", default=DEFAULT_DATA, help="the folder of kept state (cards.jsonl, snapshots.jsonl, sizes.json) and extracted tips (default: %(default)s)")
    parser.add_argument("--out", help=f"the page (default: <data>/{PAGE_NAME})")
    parser.add_argument("--walked", metavar="REVISION", help="only print the S7 meters (walked, rejected, empty roots, by effect) of the revision's compiler compiling itself, measured as the page measures it (extracted, empty warm state): a landing's merge message says `vitals walked <base> -> <merge>, rejected <base> -> <merge>, empty roots <base> -> <merge>, by effect <base> -> <merge>` from two of these")
    options = parser.parse_args()
    vitals = Vitals(options.data, options.out or os.path.join(options.data, PAGE_NAME))
    if options.walked:
        sys.exit(vitals.print_walked(options.walked))
    vitals.page()


if __name__ == "__main__":
    main()
