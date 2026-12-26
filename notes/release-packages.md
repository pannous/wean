# The packages of a release  

`.github/workflows/package.yml` builds wean for Linux and for Macs, on x86_64 and on arm64, and tries it. It is started by hand:  

```bash
gh workflow run package.yml -f commit=<commit>                         # the archives stay with the run for 5 days
gh workflow run package.yml -f commit=<commit> -f system=macos-x86_64  # for one system alone
gh workflow run package.yml -f commit=<commit> -f width=narrow         # with a lean of 32 bits, a package `…-narrow`
gh workflow run package.yml -f commit=<commit> -f release=<release>    # and they go to that release, if every trial is right
gh workflow run package.yml -f commit=<commit> -f tried=<run>          # an earlier run's archives, tried again without a build
gh workflow run package.yml -f commit=<commit> -f tried=<release>      # those of a release
```

A release that exists gets the archives as further files; another becomes a prerelease. None is made the latest. The systems are rows of two tables in the job `plan`: on what each is built and with which library of wasmtime, and where it is tried.  

## What they run on  

- **Linux: glibc 2.28 or later** (Debian 10, Ubuntu 18.10, RHEL 8), as wasmtime's own library asks for. All is built in a container of that age. The solver holds its C++ library itself.  
- **Macs: macOS 13 or later**, by the deployment target of what is compiled.  
- **Processors**: x86-64-v2, those since about 2009; on Linux with ARM armv8-a, all of 64 bits, a Raspberry Pi 4 too; on Macs with Apple chips M1. wasmtime else makes code for the processor that it runs on, and refuses it on one that lacks a part of it: what an M2 makes for itself does not run on an M1. `host/host.c` names the target instead, for what users build as well, and does not compile for a system that has none.  

`scripts/wasm.sh package` refuses a program that asks for a newer system (`OLDEST_GLIBC`, `OLDEST_MAC`), and code that asks for more of the processor (`OLDEST_PARTS`): wasmtime notes in each `.cwasm` what it asks for.  

## How they are made  

No Lean is installed: the seed makes Lean's library first, then `wasm.sh wean` stands on that. To translate a `lean` of 64 bits takes 12 GB of memory, one of 32 bits 9 (notes/address-width.md). On a Linux runner of 4 cores the library takes about 30 minutes, wean 11 to 17, all with the trials about an hour, and 18 GB of disk; one with ARM needs half the time. An M1 of GitHub's, with 3 cores and 7 GB of memory, takes an hour too.  

GitHub's Intel Macs (4 cores, 14 GB of memory, about 100 GB of disk free) take twice as long: the library 65 to 85 minutes, wean 36, the archive 11, all with the trials two hours; 15 GB of disk. Apple's own tools are enough, the old bash included. Homebrew compiles much of what it is asked for on them, which takes longer than it is worth.  

## How they are tried  

`test/backend/alone.sh <package> <empty folder>` holds the trials for all systems, without the tree, without a Lean, without a network, by a user who may not write into the package.  

- On Linux it runs in containers of the oldest C library and of a system of today. lean, cadical and leantar also run on an emulated old processor (Nehalem of 2008, and the Cortex-A72 of a Raspberry Pi 4), with the old system's libraries, as those of a new one may need a newer processor themselves.  
- On Macs it runs on another machine than the build's, on each system that GitHub has, and closes the tree, Homebrew and the network itself.  

## What to know of the systems  

- glibc before 2.33 has `stat` and `lstat` only for its linker, so `dlsym` does not find them. On an Intel Mac `dlsym` finds under the names `stat`, `lstat`, `opendir` and `readdir` functions with an older layout. `host/host.c` brings what C's headers mean by these names.  
- GNU's own archive format cuts the times of files to seconds, and so does the Mac's rsync. The library's image knows a file by its whole time (`wean/Runtime/Image.lean`), so all is copied and packed in the format pax. Unpacked by a tool that cuts the times too, all runs without the image: slower, and large links run out of memory.  
