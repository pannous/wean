# kernel: Init, part 1 of 12  

Commit e940a5f, Linux x86_64, 55 of 55 files, 2026-12-22 10:45:17.  

```
WORST: wean accepts, Lean does not: 0
alike: 30539 declarations, 55 files
```

No reproducers: no declaration differs.  

## The box  

`nproc` 4, memory 16087 MB, `RUNNERS` 3; the part took 3 minutes, all of it from the start of the box 8 minutes.  

Section 2 answered as written: every line of `test_compare.sh` ✓, then `alike: 4854 declarations, 1 files` with 0 at `WORST`.  

- `sudo bash ../cloud-toolchain.sh` failed: `curl: (6) Could not resolve host: release-assets.githubusercontent.com`, probably as sudo drops the box's proxy variables. The fallback without sudo, already root, worked.  
- `refresh-seed.sh --fetch` prints a 404 of curl first, as there is no archive for Linux-x86_64; it then takes the modules of Darwin-arm64 and builds the native wap here, in 28 seconds.  
- warp as the host, linking on Linux, the oracles built by `leanc`, unpacking Lean (zstd) and cloning lean4 and lean4export worked as written.  
