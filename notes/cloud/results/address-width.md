# Addresses of 64 bits: the tests that decide, and an image of a package  

Job `notes/cloud/jobs/address-width.md`, begun at 28f418c0bc3dbb09670c32bf30e0f4524a52af70, on the branch `results/address-width`. Lean 4.34.1, Mathlib v4.34.1 (d13f23b), Wasmtime 51.0.2, Linux x86_64, 4 processors, 15.7 GB, 2026-12-26. MB are of 2^20 bytes.  

**In short**: no test tells the two widths apart. In 3,615 rows of the suites and 65 checks of the certificates' program each row of the wide run is the row of the narrow one. What differs from what Lean's suite expects differs in both, seven rows, all known. An image of a package is built: a plain `import Mathlib` takes 5.8 s with it and 15.1 s without, and 461 MB of its own memory in the place of 6273; Lean takes 3.9 s and 432 MB. The answers are the same.  

## The steps  

| step | state | minutes | disk in use after it |  
|---|---|---|---|  
| setup: zstd 0.1, toolchain 0.3, seed 0.4, Lean 0.2, its source 1.1, wasmtime, `wasm.sh wean` 16.5, `lake` 0.3 | as the note says | 19 | 30 GB (9 before) |  
| `wean --wide` 13.8, `lake --wide` 0.6 | second try, see below | 14 | 34 GB |  
| Mathlib with its built files, beside the build | | 2 | 7.4 of these |  
| 1. the tests in both widths, two rows of runners beside each other | alike | 79, from 6:14 to 7:33 | 34 GB |  
| 2. a trial with what was there | worth it | 4 | 8 GB, removed again |  
| 2. the image: note, maker, reader, tests | built, right in both widths | 109, from 5:58 to 7:47, most of it beside the setup and step 1 | 49 GB with a second tree and Mathlib's image |  
| the tests again with the new programs | alike | 21 | 49 GB |  

## 1. The tests that decide  

| | narrow | wide | minutes, narrow and wide |  
|---|---|---|---|  
| `compare.sh lean/tests/pkg lean/tests/lake/{tests,examples}` | 100 alike, 2 with-c, 6 left-out | the same | 8.8, 9.7 |  
| `compare.sh lean/tests/{docparse,misc,server} lean/doc/examples` | 218 alike | 218 alike | 1.9, 2.0 |  
| `compare.sh --every 20 lean/src/Std lean/src/Lean` | 85 alike | 85 alike | 1.1, 2.0 |  
| `compare.sh lean/tests/elab`, whole | 3128 alike, 5 differ | the same | 28, 31 |  
| `compare.sh lean/tests/compile`, whole | 68 alike, 3 left-out | the same | 2.7, 1.6 |  
| `probes/certificates/test/run.sh` | 65 ✓ | 65 ✓ | 10.8, 9.9 |  

"The same" is the comparison of the two files of rows, line by line with their details; for the packages of their names and results. Other work ran beside them, so the minutes say nothing about the widths. `SECONDS_EACH` was 120, as in `test/part.sh`, and there were two runners for each width.  

**No fault of one width was found**, so nothing was to be fixed.  

What differs in both:  

| rows | cause | whose |  
|---|---|---|  
| `elab/async_dns` | the box answers 8.8.8.8 where the test asks for the name `dns.google` | the box |  
| `elab/async_tcp_server_client`, `elab/async_udp_sockets` | no IPv6 | the box |  
| `elab/file_not_found` | the run is root's, who may write a read-only file | the box |  
| `elab/openssl` | the version of OpenSSL is 0 in wean (`lean_openssl_version` in `wean/Runtime/Toolchain.lean`) | wean |  
| `lake/examples/ffi`, `lake/examples/reverse-ffi` | C of the package on Lean's objects; C's linker on a library of wean's | wean, refused on purpose |  

For the first four Lean's own `lean` gives the same output here, byte for byte.  

`probes/certificates/test/run.sh` did not take `--wide`. It does now, by `programs.sh`; the program is built in a folder of its own for each width, for both would else be built in one place. No expected answer was changed.  

## 2. An image of a package  

```bash
lake env lean --write-image=Mathlib
```

The design is in `notes/package-image.md`; in short:  

- **The command** is a switch of wean's `lean`, called by `lake env` as other calls of `lean` in a package: `lean` knows where modules are found, and has the memory laid out as it will be where the image is used. It names a module, so the image holds what `import` of it reads and nothing else; a package's own modules, which change each hour, stay out unless they are named. A target of lake would be a change of Lean's own lake. Nothing makes an image unasked.  
- **The places**: the library's image is at the upper end of the memory, each image of a package right below the lowest that is on the path, and the heap grows from below. An image leaves out what another on the path has, so a package on Mathlib gets a small one below Mathlib's.  
- **When they do not suffice**: a third of the memory is kept for programs, and an image that would leave less is refused before it is written. Narrow, for Mathlib, after 54 s of measuring: `an image of 8908 modules takes 4350 MB. Of the 4095 MB of memory, 1469 MB belong to the images that are there and 1365 MB are kept for programs, so there is room for 1261 MB`. Two images made for one place, on different paths: the first is used, and the other is named with the one that has its place.  
- **A file that is another now** is named once for each image, on the error channel, with what makes the image anew; it is read as without an image. The same holds for `library.image`, which was silent.  
- By the same code `wean/Image.lean` makes `library.image`. It now takes the memory of one piece in the place of the whole image.  

### What it gives  

Files without `module`, wide, the lowest of three; nothing else ran. The runs of one row came one after another, not in turn: Mathlib's files and its image do not both stay in the system's cache beside a program of 6 GB, so in turn each would have measured the disk.  

| | with the image: s | own, MB | peak, MB | without: s | own, MB | peak, MB | Lean: s | own, MB | peak, MB |  
|---|---|---|---|---|---|---|---|---|---|  
| `import Mathlib` alone | 5.8 | 461 | 6476 | 15.1 | 6273 | 7443 | 3.9 | 432 | 6411 |  
| and a theorem by `exact?` | 31.5 | 2072 | 8197 | 36.9 | 7886 | 8740 | 15.1 | 2274 | 8341 |  

`lake build` of a package with one `module` that says `import Mathlib` and proves by `ring`, the second run of each; only public parts are read there. Lake's own work is most of the whole:  

| | with the image | without | Lean |  
|---|---|---|---|  
| the module | 4.4 s | 6.4 s | 3.3 s |  
| all of `lake build` | 13.0 s | 14.1 s | 10.1 s (one run) |  

62 % less time for the import, 15 % for `exact?`, whose search is most of it. The peak has the mapped files in it, which the system may take back.  

| the image of Mathlib with all its packages | |  
|---|---|  
| modules | 8908 |  
| size | 5820 MB; the module files are 5850 MB, with 55 modules that `Mathlib` does not import |  
| to make it, three runs | 28.9, 21.9, 21.5 s |  
| memory for that | 1438 MB at the peak, the library's image and the written pieces that are mapped among it |  

**The trial before it was built**: `library.image` made of the library and Mathlib together, by the programs as they were. `import Mathlib` took 11.0 s in the place of 21.9 beside other work, 457 MB in the place of 6273. So it was built.  

### Is it right?  

| | narrow | wide |  
|---|---|---|  
| `test/backend/image.sh`, new: Lean's answers without an image, with one, with two, with stale, cut, moved and overlapping ones; a stale file of the library | 21 alike | 21 alike |  
| 39 modules of Mathlib (every 220th), compiled with the image and without: what is said and all files written | | alike, byte for byte |  
| the `.olean`, `.ilean` and `.ir` files of that `lake build` | | Lean's, byte for byte, with the image and without |  
| both files of the first table | | Lean's output, byte for byte |  
| `test/backend/{plugin,command}.sh`, `compare.sh test/backend/elab` | 26, 13, 14 alike | 26, 13, 14 alike |  
| `test/backend/{foreign,certificates}.sh` | the one known line of each | the same |  
| `test/backend/width.sh` | right, for both | |  
| `compare.sh --every 20 lean/tests/elab lean/tests/compile` | 160 alike | 160 alike |  
| `compare.sh --every 20 lean/src/Std lean/src/Lean` | 85 alike | 85 alike |  
| `compare.sh lean/tests/pkg lean/tests/lake/{tests,examples}` | 100 alike, 2 with-c, 6 left-out | the same |  
| `probes/certificates/test/run.sh` | 65 ✓ | 65 ✓ |  

A disk that is full while an image is written ends it with `no space left on device`, exit 1, and leaves nothing behind (tried by hand).  

## What did not go as designed  

1. **To translate wide `lean` takes 12 GB of memory** (`host compile`, that is Wasmtime; the narrow one had 8.8 when it was looked at). The first try of `wasm.sh wean --wide` ran beside the tests of the packages and was killed by the system; the second, almost alone, went through. A box of 16 GB has to do nothing else while it is made.  
2. **`library.image` has another form** (its index names folders), so its mark is another. A wean that meets the one from before says so and reads the files; `wasm.sh wean` makes it anew.  
3. Two calls of `wasm.sh build` for the two widths at the same moment disturb each other in `data/lean/modules/widths`: `Width.lean names no width`. It was met once, by a test started in both widths at once; the test ran again alone.  
4. `test/backend/elab/task_limit.lean` counts how many tasks sleep at once for half a second, and fails now and then on a box with much other work, with the old programs too. Alone it is alike.  
5. The first narrow image of the library was refused by the maker's own check: two empty files had one row in the first sketch of the index and two in the last one. Each row of the sketch has a number of its own now.  
6. This box is slower with the disk than the one before: `import Mathlib` without an image took 12.5 s there and 15.1 here. Compare only within this report.  

## Open points  

- **Which width is the default** is for you to decide. What speaks against 64 bits is only what was measured before: a fifth more time and a third more memory. No test does.  
- README.md does not name `--write-image`. A sentence for it: "`lake env lean --write-image=Mathlib` makes an image of Mathlib once, 5.7 GB on the disk, and `import Mathlib` takes 6 s from then on in the place of 15."  
- With the image, 1.8 s are left between wean and Lean for the import, and a factor of two for `exact?`: that is the code, no longer the reading.  
- An image that is made anew while another lies below it goes below that one too, so its old place stays empty until the other is made anew as well.  
- `lake update` leaves a stale image behind, which is said at the next import but not made anew: 5.7 GB that serve nobody until then.  
- Not tried: a Mac, ARM, `test/backend/packages.sh` with the new programs, and a box with less memory than the image has.  
- `scripts/wasm.sh publish --wide` and `.github/workflows/package.yml` with both widths; a program of more than 16 GB.  

## The box  

`zstd` came by `apt-get install`. The seed's 404 for Linux is as the note says. The new programs were built and tried in a second clone, so that the tests of step 1 kept theirs.  
