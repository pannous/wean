# The package for Linux  

`.github/workflows/linux-package.yml` builds wean for Linux on x86_64 and tries it. It is started by hand:  

```bash
gh workflow run linux-package.yml -f commit=<commit>                       # the archive stays with the run for 5 days
gh workflow run linux-package.yml -f commit=<commit> -f release=<release>  # and goes to that release, if every trial is right
gh workflow run linux-package.yml -f commit=<commit> -f tried=<run>        # an earlier run's archive, tried again without a build
```

A release that exists gets the archive as one more file; another becomes a prerelease. None is made the latest.  

## What it runs on  

- **glibc 2.28 or later** (Debian 10, Ubuntu 18.10, RHEL 8), as wasmtime's own library asks for. All is built in a container of that age, and `scripts/wasm.sh package` refuses a program that asks for more (`OLDEST_GLIBC`). The solver holds its C++ library itself.  
- **x86-64-v2**, the processors since about 2009. wasmtime else makes code for the processor that it runs on, and refuses it on one that lacks a part of it. `host/host.c` names the target instead, for what users build as well.  

## How it is made  

No Lean is installed: the seed makes Lean's library first, then `wasm.sh wean` and `lake` stand on that. On a runner of 4 cores the library takes about 30 minutes, wean 11 to 17, all with the trials about an hour, and 18 GB of disk.  

## How it is tried  

`test/backend/alone.sh <package> <empty folder>` holds the trials for both systems. On Linux it runs in containers of the oldest C library and of a system of today, without the tree, without a Lean, without a network, by a user who may not write into the package. lean also runs on an emulated processor of 2008, with the old system's libraries, as those of a new one may need a newer processor themselves.  

## What to know of Linux  

- glibc before 2.33 has `stat` and `lstat` only for its linker, so `dlsym` does not find them; `host/host.c` brings them.  
- GNU's own archive format cuts the times of files to seconds. The library's image knows a file by its whole time (`wean/Runtime/Image.lean`), so the archive is in the format pax. Unpacked by a tool that cuts the times too, all runs without the image: slower, and large links run out of memory.  
