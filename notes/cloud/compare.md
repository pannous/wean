# Long comparisons with Lean in the cloud  

You compare wean (repo pannous/wean, branch main) with Lean 4.34.1 on Linux, unattended: one part of one job, named in your prompt as `<job> <number>/<parts> [<areas>]`. Never wait for input. Your session stays alive until the part has ended: the box dies with it.  

Never edit `kernel/`, `parser/` or anything else but your results file; never alter a test to make a problem go away; no agent attribution in a commit.  

## The jobs  

| job | what one part does | parts |  
|---|---|---|  
| `kernel` | modules of Lean's library, each as a file of its own declarations with what they need, through wean's kernel and Lean's | 12 |  
| `twins` | the same files with mutants beside every declaration: does wean ever accept what Lean refuses? | 24 |  
| `parser` | Lean's files: the syntax trees wean reads against Lean's, command by command | 12 |  
| `read` | Lean's own tests, elaborated by Lean's frontend as WebAssembly on wean's kernel, against the output they expect | 8 |  
| `lake` | Lean's test packages, built and run by Lean's Lake as WebAssembly, without C | 3 |  
| `script` | the rest of Lean's suite, each file judged by the script of its folder, with wean's `lean` | 1 |  
| `package` | packages of others (`test/backend/packages.txt`: Batteries, Aesop …), fetched from GitHub, built by wean's lake and by Lean's: each module's files and messages, and the commands the package brings | 1 |  
| `library` | modules of Lean's library compiled by Lean's frontend as WebAssembly on wean's kernel, against the files Lean ships, byte for byte | 6 |  
| `certificates` | every theorem of Lean's library, the packages and Mathlib, checked by wean's kernel and by Lean's own, with a record of each (`notes/certificates.md`): the count, the statement and the axioms are to be the same. It fetches Mathlib's built files, some GB, from cache.mathlib.org, which the environment has to allow | 6 |  

- `kernel`, `twins` and `library` take the areas Init, Std, Lean (2356 modules). `parser` takes Init, Std, Lean, tests/elab (5486 files), `read` takes tests/elab, tests/elab_fail, tests/elab_bench, tests/server_interactive, tests/compile and tests/compile_bench (about 3700), `lake` takes tests/pkg, tests/lake/tests, tests/lake/examples and tests/misc_dir (111 folders). Without areas a part holds its share of all.  
- `test/part.sh` deals the files out in turn, so any number of parts gives boxes of about the same work. Another count is only another number in the prompt; all parts of one run name the same.  
- A module alone holds the theorems of other modules as axioms (`test/kernel/alone.sh`): each theorem is checked once, in the module that proves it, so all modules together are all of Lean and one costs seconds and megabytes. A whole module with every proof it stands on (`test/kernel/oracle.sh export <Module>`) says no more, and Lean's own verdict on it takes from minutes to hours; only the check below runs one.  
- The order to start them in: `kernel` for Init, then for Std and Lean, `parser`, `twins` last.  

## What was only tried on a Mac  

A `parser` part and a `twins` part to their end: look closely and report what differs. A `kernel` part of 55 modules takes 3 minutes on 4 cores, the setup 5; the seed's 404 for a Linux archive is no fault, its native wap is built on the box.  

## 1. The box  

Every command is run in the checkout. Each tool call is a new shell: start each with `. /etc/profile.d/wap-toolchain.sh &&` once that file is there.  

```bash
[ "$(uname -s)" = Linux ] || { echo "not Linux: stop"; exit 1; }
nproc; free -m; df -h .
git fetch -q origin main && git checkout -q --detach origin/main && git log -1 --format=%h
```

If `uname -s` is not Linux, stop at once and do nothing else. The box needs 15 GB of free disk and 8 GB of memory; for the parts that `wasm.sh wean` is made for 15 GB of memory, 12 of them for its largest step, beside which nothing else may run.  

wap's toolchain (warp, a `wap` that runs modules, wasm2c, clang as `cc`), without a seed, as wap's lock is not wean's:  

```bash
curl -fsSL --retry 3 https://github.com/pannous/wap/releases/download/cloud-toolchain/cloud-toolchain.sh -o ../cloud-toolchain.sh
sudo -E bash ../cloud-toolchain.sh || bash ../cloud-toolchain.sh
```

wean's seed: the modules of the release `wap-seed.lock` names, the same on every system, and a native wap built here from `wap/extensions/native` (about a minute). It ends with `refresh-seed: … fetched`:  

```bash
. /etc/profile.d/wap-toolchain.sh && bash scripts/refresh-seed.sh --fetch
```

All of Lean (the toolchain's archive holds only its Init library), where elan would put it, and its source:  

```bash
lean_home=$HOME/.elan/toolchains/leanprover--lean4---v4.34.1
release=https://github.com/leanprover/lean4/releases/download/v4.34.1
mkdir -p "$lean_home" data
if command -v zstd >/dev/null; then
	curl -fsSL --retry 3 "$release/lean-4.34.1-linux.tar.zst" -o data/lean.archive
	echo "47bf4bbd78f70c2e9670598ab7124d92b6efb7330ff33e5fbb4030f6fd72e4e4  data/lean.archive" | sha256sum -c &&
		tar --zstd -xf data/lean.archive -C "$lean_home" --strip-components=1
else
	curl -fsSL --retry 3 "$release/lean-4.34.1-linux.zip" -o data/lean.archive
	echo "3013aba02bb8bf31b1cf8c9d956d60fb95bb1c10920dfe91abcaa59cb461ddac  data/lean.archive" | sha256sum -c &&
		unzip -q data/lean.archive -d data/lean.unpacked && cp -a data/lean.unpacked/*/. "$lean_home/" && rm -r data/lean.unpacked
fi
rm data/lean.archive
"$lean_home/bin/lean" --version   # 4.34.1
[ -d lean ] || git clone -q --depth 1 --branch v4.34.1 https://github.com/leanprover/lean4 lean
```

A step that fails is not worked round: end with its command and its last 30 lines.  

## 2. Are the answers sane?  

Before `kernel` or `twins`, wasmtime's C library as below for `read`, for they run wean's own kernel (`wean/Kernel`). The last line must be `alike: 4854 declarations, 1 files`, with 0 at `WORST` and no other difference:  

```bash
. /etc/profile.d/wap-toolchain.sh
bash test/kernel/test_compare.sh   # every line ✓
bash test/kernel/oracle.sh export Init.Data.List.Basic >data/List.Basic.ndjson
WEAN_KERNEL=wean COMPARE_SECONDS=1200 bash test/kernel/compare.sh data/List.Basic.ndjson
```

Before `parser`. The last line must be `alike: 1 of 1 files whole, …`:  

```bash
. /etc/profile.d/wap-toolchain.sh
bash test/parser/test_compare.sh   # every line ✓
bash test/parser/compare.sh --warm Init
bash test/parser/compare.sh lean/src/Init/SizeOf.lean
```

Before `read`, `library`, `lake`, `script` and `package`. First, and for `kernel` and `twins` too, wasmtime's C library, on which wean's host is built (`host/host.c`):  

```bash
mkdir -p data/host/wasmtime
curl -fsSL --retry 3 https://github.com/bytecodealliance/wasmtime/releases/download/v51.0.2/wasmtime-v51.0.2-x86_64-linux-c-api.tar.xz -o data/engine.archive
echo "f3ba9833ebf8de262d21e1fa0c3ad584911d4525719d17c4ad912edf3efdfd72  data/engine.archive" | sha256sum -c &&
	tar -xJf data/engine.archive -C data/host/wasmtime --strip-components=1
rm data/engine.archive
```

Then the first line builds the command, and the last must say `1 alike`:  

```bash
. /etc/profile.d/wap-toolchain.sh
bash scripts/wasm.sh wean
echo '#eval 1+1' | data/lean/wean/bin/lean --stdin   # 2
bash test/backend/compare.sh lean/tests/elab/1018.lean
bash test/backend/compare.sh lean/src/Init/Core.lean   # before `library`: 1 alike
bash scripts/wasm.sh current lake && bash test/backend/compare.sh lean/tests/pkg/homo   # before `lake` and `package`: 1 alike
```

Before `certificates`, after wasmtime and `wasm.sh wean`: all lines up to `in the other order too` must be ✓. A ✗ below it concerns other commands of the program: put it in the report with what it says, and start the part all the same.  

```bash
bash probes/certificates/test/run.sh
```

Parts without Mathlib need the packages first: `bash test/backend/packages.sh`. Where the text of the run names a commit, `git checkout -q --detach <commit>` takes the place of `origin/main` for everything but this note: all parts have to be checked by the same program files.  

Another answer means the box, the seed or wean differs here from the Mac: do not start the part. Push what you saw as your results file (step 4), as that is a finding of its own.  

## 3. The part  

```bash
. /etc/profile.d/wap-toolchain.sh
export RUNNERS=<the smaller of nproc and memory in GB / 4>
nohup bash test/part.sh <job> <number>/<parts> [<areas>] >data/part.log 2>&1 &
```

Run it in the background and wait for its end by a completion notice or a monitor, never by ending the session. After each batch of 48 files it writes `notes/cloud/results/<job>-<areas>-<number>-of-<parts>.md`: counts, causes with the most frequent first, the shortest example of each. Started again after a break it goes on where it stopped. All rows stay in `data/part/<the same name>/*.tsv`; the kernel's files that are not alike in `differing/` there.  

`parser` first reads every module of its areas once (all of Lean for the tests) and keeps what each adds to the grammar; that takes longest and is said in `data/part.log`.  

## 4. The results  

Below the file's block add, by hand, the smallest reproducers: for each case of `WORST`, and for the ten most frequent other causes, what is left when everything not needed is cut away, with both answers.  

- kernel: cut the file in `differing/` to the declaration and what it needs: `test/kernel/oracle.sh export <Module> -- <constant>` writes one constant with all it stands on. Give the constant, its module and both verdicts.  
- read: a `.lean` file of a few lines for which `data/lean/wean/bin/lean` and the toolchain's `lean` answer differently, with both answers; group the rows by cause first.  
- library: for each cause the module, which of its files differ, and the first object that does; where it is an error, a file of a few lines as for `read`.  
- lake: for each cause the folder, the command of its script that failed and the last lines of both outputs.  
- package: for each cause the module, and a file of a few lines as for `read`; both builds stay in `data/packages/{wean,lean}/<package>`, with their logs beside them.  
- parser: a `.lean` file of a few lines that `bash test/parser/compare.sh <file>` still tells apart.  

- certificates: every line that begins with `differs:`; the seconds of each checker; the reason of each theorem without a record, with an example of each; a process that failed, with the last 30 lines of its log in `data/certificates/`; `df -h .` and `du -sh data/certificates/mathlib`.  

Then one line on the box: `nproc`, memory, minutes, and any step of this note that did not work as written.  

Push it on a branch of its own, after every hour of a long part and at the end:  

```bash
export GIT_AUTHOR_NAME=pannous GIT_AUTHOR_EMAIL=pannous@users.noreply.github.com GIT_COMMITTER_NAME=pannous GIT_COMMITTER_EMAIL=pannous@users.noreply.github.com
git add notes/cloud/results/<file>.md && git commit -q -m "test: <job> <number> of <parts> against Lean, <the counts>"
git log -1 --format='%an <%ae> | %cn <%ce>%n%b'   # pannous twice, and nothing below
git push -f origin HEAD:refs/heads/results/<job>-<areas>-<number>-of-<parts>
```

The records of `certificates` go on a branch of their own that holds nothing else, never on the one of the report:  

```bash
name=certificates-<number>-of-<parts>
blob=$(git hash-object -w "data/certificates/$name.tar.xz")
tree=$(printf '100644 blob %s\t%s\n' "$blob" "$name.tar.xz" | git mktree)
git push -f origin "$(git commit-tree "$tree" -m "$name"):refs/heads/records/$name"
```

Your final report: the counts, each case of `WORST`, the three most frequent causes, what did not work.  

