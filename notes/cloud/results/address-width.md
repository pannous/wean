# Addresses of 64 bits: the tests that decide, and an image of a package  

Job `notes/cloud/jobs/address-width.md`, begun at 28f418c0bc3dbb09670c32bf30e0f4524a52af70, on the branch `results/address-width`. Lean 4.34.1, Mathlib v4.34.1 (d13f23b), Wasmtime 51.0.2, Linux x86_64, 4 processors, 15.7 GB, 2026-12-26. MB are of 2^20 bytes.  

**In short**: no test tells the two widths apart. In 3,615 rows of the suites and 65 checks of the certificates' program each row of the wide run is the row of the narrow one. What differs from what Lean's suite expects differs in both, seven rows, all known.  

## The steps  

| step | state | minutes | disk in use after it |  
|---|---|---|---|  
| setup: zstd 0.1, toolchain 0.3, seed 0.4, Lean 0.2, its source 1.1, wasmtime, `wasm.sh wean` 16.5, `lake` 0.3 | as the note says | 19 | 30 GB (9 before) |  
| `wean --wide` 13.8, `lake --wide` 0.6 | second try, see below | 14 | 34 GB |  
| Mathlib with its built files, beside the build | | 2 | 7.4 of these |  
| 1. the tests in both widths, two rows of runners beside each other | alike | 95 | 34 GB |  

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

## What did not go as designed  

1. **To translate wide `lean` takes 12 GB of memory** (`host compile`, that is Wasmtime; the narrow one had 8.8 when it was looked at). The first try of `wasm.sh wean --wide` ran beside the tests of the packages and was killed by the system; the second, almost alone, went through. A box of 16 GB has to do nothing else while it is made.  
