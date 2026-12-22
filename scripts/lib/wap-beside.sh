# scripts/lib/wap-beside.sh: what a compiled wap compiler reads beside itself, from wap/: the types module, the Node it
# includes, the kernel, the extensions' rule files; and from the tree's root the standard library, where `use name` finds a module (sourced by
# test/wap/compile.sh and scripts/refresh-seed.sh, which copy and publish them)
source "$(dirname "${BASH_SOURCE[0]}")/wap-host.sh"
source "$(dirname "${BASH_SOURCE[0]}")/platform.sh"
source "$(dirname "${BASH_SOURCE[0]}")/slots.sh"
# this file by its real path, sourced again by functions that run after the caller changed folder
WAP_BESIDE_SCRIPT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/wap-beside.sh
# the GC heap a compile of wap or of a tool runs in, the default's, given whatever native wap is on PATH: the most a
# 32-bit heap holds (wap/extensions/native/run.wap heap_mb)
WAP_COMPILE_HEAP=(--heap-mb 4096)
# the warm state a built compiler embeds (wap/compiler.wap WARM_STATE), written from the sources before each build
WAP_WARM=wap/warm.packed
# the library compiled once a built compiler holds (wap/compiler.wap LIBRARY), written before each build
WAP_LIBRARY_MODULE=wap/types.wasm
# everything in wap/ but what the compiled compiler holds, its own source and its warm state, and the modules compiled
# there and their machine code (its library, and the copy a compiler run from source writes beside itself): a new folder there goes along
# the compiler's own source in wap/, which a build copies into the folder it builds in (test/wap/compile.sh)
WAP_SOURCE=(core compiler.wap)
WAP_COMPILED=("${WAP_SOURCE[@]}" "${WAP_WARM##*/}")
WAP_BESIDE=($(cd "$(dirname "${BASH_SOURCE[0]}")/../../wap" && ls | grep -vxF "${WAP_COMPILED[@]/#/-e}" | grep -vE '\.c?wasm$'))
# the folders of source a seed holds beside its compiler, whose certificates scripts/certify.sh signs, by their path in
# the seed, in one list the native driver reads too (wap/certificates/sources): the library, at a tree's root, and the
# types module's laws and their proofs, in its wap/ (wiki/law.md)
WAP_CERTIFIED_FOLDERS=($(<"$(dirname "${BASH_SOURCE[0]}")/../../wap/certificates/sources"))
WAP_LIBRARY=${WAP_CERTIFIED_FOLDERS[0]}
# the source a compiler's folder holds beside the compiler from a tree's root, the rest coming from wap/ (WAP_BESIDE)
WAP_SOURCES=("$WAP_LIBRARY")
# a line stating a law, a proof or an axiom: a library file holding one is read by `wap verify` only, never compiled alone
WAP_LAW_LINE='^[[:space:]]*(law|theorem|axiom|proof)[[:space:]]'
# wap_library_laws <folder>: the library files there stating laws, the proof vocabulary and each module's laws and proofs
wap_library_laws() { (cd "$1" && grep -rlE "$WAP_LAW_LINE" "$WAP_LIBRARY" --include='*.wap' | LC_ALL=C sort); }
# the files of wap/ and the library a compiler build reads, by their endings, and how many hex digits of their hash name
# the compiler built (wap_compiler_key)
WAP_BUILD_INPUTS=(-name '*.wap' -o -name '*.warp' -o -name '*.c' -o -name '*.h' -o -name '*.sh' -o -name '*.awk')
WAP_KEY_DIGITS=16
WAP_BUILD_HELPERS=(test/wap/compile.sh test/native/checks.sh scripts/lib/wap-beside.sh scripts/lib/wap-host.sh scripts/lib/platform.sh scripts/lib/slots.sh scripts/job-slot.sh scripts/guarded.sh wap/certificates/sources)
# the library module `wap verify`'s trials use (prove/laws.wap TRIALS_USE), which the proofs read with the files stating
# laws; a red check of one that test/reds.txt does not know refuses the seed, any other library red is a check line only
WAP_LIBRARY_TRIALS=laws.wap
# the test whose check lines the library's are, by the name test/reds.txt gives it
WAP_LIBRARY_TEST=wap/test_library.sh
# the tools the native wap runs beside its compiler, each a program of wap/ compiled once wherever a seed folder is made:
# its module's name there, then its source (`wap verify`, wap/extensions/native/driver.wap)
WAP_TOOLS=(verify.wasm:wap/prove/verify.wap check.wasm:wap/prove/check.wap usage.wasm:wap/extensions/usage/usage.wap fix.wasm:wap/extensions/usage/fix.wap parse.wasm:wap/extensions/reading/parse.wap)
# the lock file beside a compiler that its tools build under, so runs at once wait for one build, never each make their own
WAP_TOOLS_LOCK=.tools.lock
# the ending of the file beside a compiler that holds a tool's failed compile, its error: the runs after it fail at once
# with that error instead of each compiling it again; a new compiler folder tries anew
WAP_TOOL_FAILED=.failed
# the library module a compiler writes beside itself, named by its hash, which the tools link (extensions/wasm/library.wap)
WAP_LIBRARY_LINKED='types-*.wasm'
# a seed folder's parts, by name: the compiler, what it reads beside itself, the tools (its machine code *.cwasm is none)
WAP_PARTS=(wap.wasm "${WAP_BESIDE[@]}" "${WAP_SOURCES[@]}" "${WAP_TOOLS[@]%%:*}")
# the types module's certificates, their signature and the declarations kept beside them (typed_cache.wap), written
# into the installed seed's folder by scripts/certify.sh and published with the seed (scripts/refresh-seed.sh); a tree holds only the key that signs them
# (wap/certificates/allowed_signers), and a seed folder without them verifies by searching
WAP_CERTIFIED=(types/types.certs types/types.certs.sig types/types.certs.declarations)
# wap_certified_parts <seed folder or tree>: the certificate files it holds, by their path in a seed: the types module's
# and the modules' own, <module>.certs in each certified folder, signed together by lib/library.certs.sig (scripts/certify.sh)
WAP_LIBRARY_SIGNATURE=$WAP_LIBRARY/library.certs.sig
wap_certified_parts() {
	{ (cd "$1" && ls "${WAP_CERTIFIED[@]}" "$WAP_LIBRARY_SIGNATURE" 2>/dev/null); wap_modules_certified "$1"; } | LC_ALL=C sort
}
# wap_modules_certified <seed folder or tree>: the modules' certificate files, by their path in a seed, in the order
# their signature covers them, the one the native driver lists (driver.wap LIBRARY_CERTIFIED)
wap_modules_certified() {
	local folder
	for folder in "${WAP_CERTIFIED_FOLDERS[@]}"; do (cd "$(wap_part_at "$1" "$folder")/.." 2>/dev/null && find "$folder" -name '*.certs'); done | LC_ALL=C sort
}
# wap_part_at <seed folder or tree> <path in a seed>: where it is there, a tree holding in wap/ what a seed holds at its root
wap_part_at() { if [[ -e $1/$2 || ! -e $1/wap/$2 ]]; then echo "$1/$2"; else echo "$1/wap/$2"; fi; }
# wap_certified_copied <seed folder> <folder>: the certificates the seed folder has, copied into the other one, each
# put in place by a move, so a link standing there is replaced, never written through; one of a set whose signature
# the seed folder has, but which it no longer has itself, goes, said, as that signature fails with it there
wap_certified_copied() {
	local part
	for part in $(wap_certified_parts "$2"); do [[ -f $(wap_part_at "$1" "$part") || ! -f $1/$(wap_certified_signature "$part") ]] || { echo "certificates: $2/$part is no longer certified: removed" >&2; rm -f "$2/$part"; }; done
	for part in $(wap_certified_parts "$1"); do mkdir -p "$(dirname "$2/$part")" && cp "$(wap_part_at "$1" "$part")" "$2/$part.new" && mv -f "$2/$part.new" "$2/$part" || return 1; done
}
# wap_certified_signature <part>: the signature covering a certificate file's set, the library's or the types module's
wap_certified_signature() { if [[ $1 != types/* ]]; then echo "$WAP_LIBRARY_SIGNATURE"; else echo "${WAP_CERTIFIED[1]}"; fi; }
# wap_certified_digest <seed folder>: its certificates hashed, so what carries them is built again when they change
wap_certified_digest() { (cd "$1" && cat $(wap_certified_parts .) </dev/null) | shasum | cut -c1-$WAP_KEY_DIGITS; }
# wap_linked <folder>: the C compiler's arguments that link the native wap with wasmtime's library in <folder>/lib, which
# it finds beside itself wherever it moves (macOS names the executable's folder @executable_path, Linux $ORIGIN;
# Windows has no such path: it finds the DLL beside the executable or on the PATH, and loads it only for the functions
# imported from it, so all are, as the native wap finds each by name)
wap_linked() {
	case $(uname -s) in
		Darwin) WAP_LINKED=(-L"$1/lib" -lwarp_wasmtime -Wl,-rpath,@executable_path/lib) ;;
		MINGW* | MSYS*) WAP_LINKED=(-L"$1/lib" -Wl,--whole-archive -lwarp_wasmtime -Wl,--no-whole-archive) ;;
		*) WAP_LINKED=(-L"$1/lib" -lwarp_wasmtime -Wl,-rpath,'$ORIGIN/lib') ;;
	esac
}
# wap_seed_found: the seed the native wap on PATH starts from, wap.wasm in the wap-seed/ beside it (scripts/refresh-seed.sh)
wap_seed_found() { echo "$(dirname "$(readlink -f "$(command -v wap)")")/wap-seed/wap.wasm"; }
# wap_compiler_key <tree> <seed>: the name of the compiler the seed builds from the tree, the first digits of the hash of
# all the build reads: the seed, the build's steps (test/wap/compile.sh and this file) and the sources of wap/ and the
# library, in the bytes' order, so a compiler built on one system is the one another finds (scripts/compiler-build.sh)
wap_compiler_key() {
	perl -MDigest::SHA -MCwd=abs_path -MFile::Spec -MFile::Basename=dirname -e '
		use strict; use warnings;
		$SIG{__WARN__} = sub { die @_ };
		my ($tree, $seed, $digits, $runtime, $count) = splice @ARGV, 0, 5;
		my @patterns = grep /^\*/, splice @ARGV, 0, $count;
		my $suffix = join "|", map { quotemeta substr($_, 1) } @patterns;
		$runtime = quotemeta $runtime;
		$runtime =~ s/\\\*/.*/g;
		$seed = File::Spec->rel2abs($seed);
		my $seed_folder = dirname($seed);
		my %files = ("seed/wap.wasm" => $seed);
		opendir my $directory, $seed_folder or die "wap_compiler_key: $seed_folder: $!\n";
		for my $name (readdir $directory) {
			$files{"seed/$name"} = "$seed_folder/$name" if $name =~ /^$runtime$/;
		}
		closedir $directory or die "wap_compiler_key: $seed_folder: $!\n";
		chdir $tree or die "wap_compiler_key: $tree: $!\n";
		my $visit;
		$visit = sub {
			my ($path, $ancestors) = @_;
			if (!-d $path) { $files{"tree/$path"} = $path if $path =~ /(?:$suffix)$/; return }
			my $real = abs_path($path);
			defined $real && -r $path && -x $path or die "wap_compiler_key: cannot read directory $path\n";
			!$ancestors->{$real} or die "wap_compiler_key: directory cycle at $path\n";
			local $ancestors->{$real} = 1;
			opendir my $entries, $path or die "wap_compiler_key: $path: $!\n";
			my @names = sort grep { $_ ne "." && $_ ne ".." } readdir $entries;
			closedir $entries or die "wap_compiler_key: $path: $!\n";
			$visit->("$path/$_", $ancestors) for @names;
		};
		for my $input (@ARGV) {
			if (-d $input) { $visit->($input, {}) } else { $files{"tree/$input"} = $input }
		}
		my $manifest = Digest::SHA->new(256);
		for my $name (sort keys %files) {
			my $file = $files{$name};
			-f $file && -r $file or die "wap_compiler_key: cannot read file $file\n";
			open my $bytes, "<:raw", $file or die "wap_compiler_key: $file: $!\n";
			my $digest = Digest::SHA->new(256)->addfile($bytes)->digest;
			close $bytes or die "wap_compiler_key: $file: $!\n";
			$manifest->add(pack("N", length $name), $name, $digest);
		}
		print substr($manifest->hexdigest, 0, $digits), "\n";
	' "$1" "$2" "$WAP_KEY_DIGITS" "$WAP_LIBRARY_LINKED" "${#WAP_BUILD_INPUTS[@]}" "${WAP_BUILD_INPUTS[@]}" wap "${WAP_SOURCES[@]}" "${WAP_BUILD_HELPERS[@]}"
}
# wap_tools_built <tree> <compiler>: each tool not yet beside that compiler compiled by it, by the native wap on PATH,
# in its folder, so the tool links the library module by its name beside it and the folder can move; each put in place
# whole, so two runs building at once never read half a tool. Each tool compiles under a lock of its own, so runs
# asking at once build different tools side by side: a run first takes each tool no one builds, then waits for the
# rest. A lock is taken inside a job slot (in place in a run that holds one), so its holder's compile runs in that slot:
# a run holding a slot never waits on a lock whose holder waits for a slot
wap_tools_built() {
	local kind lock tool status
	for kind in TRY_LOCK QUEUE_LOCK; do
		lock="$kind[@]"
		for tool in "${WAP_TOOLS[@]}"; do
			[ -f "$(dirname "$2")/${tool%%:*}" ] && continue
			"$JOB_SLOT" "${!lock}" "$(dirname "$2")/$WAP_TOOLS_LOCK.${tool%%:*}" bash -c 'source "$0" && wap_tool_compiled "$@"' "$WAP_BESIDE_SCRIPT" "$@" "$tool"
			status=$?
			[ $status = 0 ] || [ $kind = TRY_LOCK -a $status = "$LOCK_HELD_ELSEWHERE" ] || return 1
		done
	done
}
# wap_tool_compiled <tree> <compiler> <tool>: the tool compiled beside the compiler, unless a run before put it there or
# failed to: a failed compile leaves its error beside the compiler, which the runs after it print and fail with
wap_tool_compiled() {
	local tool=$3 tree module=${3%%:*} building=${3%%.wasm:*}.$$.wasm folder failed errors
	tree=$(cd "$1" && pwd -P) || return 1
	folder=$(dirname "$2")
	failed=$folder/$module$WAP_TOOL_FAILED errors=$folder/$building$WAP_TOOL_FAILED
	[ -f "$folder/$module" ] && return 0
	[ -f "$failed" ] && { cat "$failed" >&2; return 1; }
	if (cd "$folder" && wap_ran "${WAP_COMPILE_HEAP[@]}" "${2##*/}" "$tree/${tool#*:}" "$building" 2>"$errors" && mv -f "$building" "$module"); then
		cat "$errors" >&2
		rm -f "$errors"
		return 0
	fi
	rm -f "$folder/$building"
	echo "wap-beside: ${tool#*:} did not compile beside $2 (kept in $failed: the runs after this one fail at once)" >> "$errors"
	mv -f "$errors" "$failed"
	cat "$failed" >&2
	return 1
}
# wap_seed_linked <seed> <folder>: the seed linked into the folder as its wap.wasm, its machine code beside it, so run
# from there it reads the library and anything its warm state lacks in that folder, the tree's copy, never the seed
# folder, which holds no source; prints the link's path
wap_seed_linked() {
	local code
	ln -sf "$1" "$2/wap.wasm" || return 1
	for code in "$(dirname "$1")"/wap-*.cwasm; do [ ! -e "$code" ] || ln -sf "$code" "$2/"; done
	echo "$(cd "$2" && pwd)/wap.wasm"
}
# wap_library_compiled <compiler>: each module of the library beside the compiler compiled once by it, by its full path,
# beside its source (`use name` finds name.wasm, core/analyze/declarations.wap MODULE_ENDINGS), a check line each:
# `✓ <module> compiles alone`, or ✗ with its error. An example (examples/) is no module; lib's unported warp files
# compile in no wap, and the proof vocabulary is verified instead (wap_library_verified). The modules compile side by
# side, as many at once as the slot's memory holds (slot_compiles), their lines in the order of their paths
wap_library_compiled() {
	local folder
	folder=$(cd "$(dirname "$1")" && pwd -P)
	export -f library_module_compiled library_checked
	(cd "$folder" && find "$WAP_LIBRARY" -name '*.wap' -not -path '*/examples/*' | LC_ALL=C sort | LC_ALL=C comm -23 - <(wap_library_laws .) | tr '\n' '\0' |
		xargs -0 -n 1 -P "$(slot_compiles)" bash -c 'library_module_compiled "$0" "$1"' "${1##*/}") | LC_ALL=C sort -k 2,2
}
# library_module_compiled <compiler> <module>: one module compiled alone by the compiler of the folder it runs in, its
# check line
library_module_compiled() {
	local error
	error=$(wap "$1" "$PWD/$2" "$PWD/${2%.wap}.wasm" 2>&1 >/dev/null)
	library_checked $? "$2 compiles alone" "$(echo "$error" | head -1)"
}
# wap_tools_beside <native wap> <tree>: the tools `wap verify` reads, present beside that wap's compiler before it
# runs one. A build of them may hold their locks (compile.sh tools_built) in the compiler's seed folder, the parent of
# bin/; this waits for that build and copies them beside this wap. A wap whose seed is the only one builds them there.
# A path that is no wap is left alone, so a missing verifier still reports itself
wap_tools_beside() {
	local beside seed module
	beside=$(dirname "$1")/wap-seed
	seed=$(dirname "$(dirname "$1")")/wap-seed
	if [ -f "$seed/wap.wasm" ] && [ ! "$seed/wap.wasm" -ef "$beside/wap.wasm" ]; then
		wap_tools_built "$2" "$seed/wap.wasm" || return 1
		mkdir -p "$beside"
		for module in "${WAP_TOOLS[@]%%:*}"; do
			[ -f "$seed/$module" ] || return 1
			cmp -s "$seed/$module" "$beside/$module" || { cp "$seed/$module" "$beside/$module.$$" && mv -f "$beside/$module.$$" "$beside/$module"; } || return 1
		done
	elif [ -f "$beside/wap.wasm" ]; then
		wap_tools_built "$2" "$beside/wap.wasm" || return 1
	fi
}
# wap_library_verified <native wap> <tree>: each library file stating laws, the proof vocabulary and each module's laws
# and proofs, verified by that wap as `wap verify` reads a program's `use logic`, a check line each: ✗ with the first
# refusal it names; a verdict, an Axiom or an Untested law, is no refusal. The tools are waited for first, so a fresh
# compiler folder verifies when their build holds the lock, never before the module exists
wap_library_verified() {
	local module refusal output status fatal=0
	wap_tools_beside "$1" "$2" || return 1
	for module in $(wap_library_laws "$2"); do
		status=0
		output=$("$1" verify "$2/$module" 2>&1) || status=$?
		refusal=$(printf '%s\n' "$output" | grep -m1 -E "$module line [0-9]+:[0-9]+: ")
		if [ "$status" != 0 ] && { [ "$status" != 1 ] || [ -z "$refusal" ]; }; then
			refusal="verifier exited $status: $output"
			fatal=1
			printf '%s\n' "$refusal" >&2
		fi
		[ -z "$refusal" ]
		library_checked $? "$module verifies" "$refusal"
	done
	return "$fatal"
}
# library_checked <status> <check> <error>: one check line, as test/wap/run.sh reads them
library_checked() { [ "$1" = 0 ] && echo "✓ $2" || echo "✗ $2: got ${3:0:300}"; }
# wap_library_refused <tree>: of the check lines read, each red one of a module the proofs read (WAP_LIBRARY_TRIALS and
# wap_library_laws)
# that the tree's test/reds.txt does not know, named; status 1 when there is one
wap_library_refused() {
	local line check module refused=""
	while IFS= read -r line; do
		check=${line#✗ } && check=${check%%: got *} && module=${check%% *}
		# grep -q stops reading at its match, which under pipefail turns a pipe's status into its writer's broken pipe
		[[ $line == ✗* ]] && grep -qxF "$module" <(echo "$WAP_LIBRARY/$WAP_LIBRARY_TRIALS"; wap_library_laws "$1") || continue
		grep -qxF "$WAP_LIBRARY_TEST: $check" <(sed 's/^\[[^]]*\] //' "$1/test/reds.txt") || refused="$refused $check;"
	done
	echo "$refused"
	[ -z "$refused" ]
}
# wap_beside_copied <tree> <folder>: all of it copied from the tree into the folder
wap_beside_copied() {
	(cd "$1/wap" && cp -R "${WAP_BESIDE[@]}" "$2/") && (cd "$1" && cp -R "${WAP_SOURCES[@]}" "$2/")
}
# wap_beside_mirrored <tree> <folder>: the folder holds exactly that beside its compiler, wap.wasm and the machine code
# *.cwasm (refresh-seed's to remove): copied, whatever the tree no longer has removed, one line naming it
wap_beside_mirrored() {
	local kept=" ${WAP_PARTS[*]} " entry removed="" synced
	for entry in "$2"/*; do
		case "$kept" in *" ${entry##*/} "*) continue ;; esac
		case "${entry##*/}" in *.cwasm) continue ;; esac
		rm -rf "$entry" && removed="$removed ${entry##*/}"
	done
	synced=$(cd "$1/wap" && rsync -a --delete -i "${WAP_BESIDE[@]}" "$2/" && cd .. && rsync -a --delete -i "${WAP_SOURCES[@]}" "$2/") || return 1
	removed="$removed $(echo "$synced" | sed -n 's/^\*deleting *//p' | tr '\n' ' ')"
	[ -z "${removed// /}" ] || echo "wap-beside: removed from $2:${removed% }"
}

# One stage of wap's bootstrap (test/wap/compile.sh and scripts/refresh-seed.sh): a compiler building wap's compiler
# from the source in a wap folder, which holds compiler.wap, core/ and types/, and beside them what the compiler built
# holds. A file in the wap folder, named as written there, relative where the folder is the current one ("."), so two
# builds of one source are the same bytes wherever they ran
wap_file() { if [ "$1" = . ]; then echo "$2"; else echo "$1/$2"; fi; }
# wap_stage_prepared <compiler> <seed> <wap folder>: what the compiler built holds, written beside its source first:
# the warm state, written by its full path so the state's paths are marked as the wap folder's (extensions/warm.wap
# marked), and once, by the first compiler built from the tree, the library: compiled by it beside itself from the types
# module there, on the paths its build reads. A later compiler holds that library already and keeps it, as its own
# words would be declared twice; the seed writes neither (it may write older ones) and its compiler holds none
wap_stage_prepared() {
	local folder library own warm
	folder=$(dirname "$1") library=$(wap_file "$3" "${WAP_LIBRARY_MODULE##*/}") warm=$(wap_file "$3" "${WAP_WARM##*/}")
	own=$(wap_file "$folder" "${WAP_LIBRARY_MODULE##*/}")
	[ "$1" != "$2" ] || { : >"$library" && : >"$warm"; return; }
	if [ ! -s "$library" ]; then wap_ran "$1" --sources "$(wap_file "$folder" types/types.wap)" "$own" && { [ "$own" -ef "$library" ] || cp "$own" "$library"; } || return 1; fi
	wap_ran "$(cd "$folder" && pwd -P)/${1##*/}" --sources warm "$warm"
}
# wap_stage_compiled <compiler> <seed> <wap folder> <output>: wap's compiler compiled from the folder's source, which a
# compiler built from the tree reads as sources, built fast, its ints wrapping i64s (wiki/fast.md), and the seed as a program
wap_stage_compiled() {
	local sources=(--sources --fast)
	[ "$1" != "$2" ] || sources=()
	wap_ran "$1" ${sources[@]+"${sources[@]}"} "$(wap_file "$3" compiler.wap)" "$4"
}
# wap_staged_checked <wap> <tree> <scratch>: a native wap checked as it will be used, run in the scratch folder: an
# expression, a program using the host's files, and the tree's test_hello with the seed beside it (wap-seed/ in its
# folder); prints what failed (scripts/refresh-seed.sh, scripts/install.sh)
wap_staged_checked() {
	local wap=$1 tree=$2 scratch=$3 files
	printf 'use os\nuse file\npath = temp_file()\nappend_file(path, "kept")\nprint read(path)\ndelete_file(path)\n' >"$scratch/files.wap"
	[ "$(cd "$scratch" && "$wap" '1+1' 2>&1)" = 2 ] || { echo "fails to run 1+1"; return 1; }
	files=$(cd "$scratch" && "$wap" files.wap 2>&1)
	[ "$(echo "$files" | head -1)" = kept ] || { echo "runs no program using files ($(echo "$files" | tail -1 | cut -c1-200))"; return 1; }
	PATH="$(dirname "$wap"):$PATH" bash "$tree/test/wap/test_hello.sh" >"$scratch/hello.log" 2>&1 && ! grep -q '✗' "$scratch/hello.log" || { echo "fails test_hello: $(grep -m1 '✗' "$scratch/hello.log")"; return 1; }
}
