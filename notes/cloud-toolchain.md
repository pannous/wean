# wap in a Claude cloud box  

A cloud box gets wap's toolchain as one prebuilt archive, `wap-cloud-toolchain-linux-x86_64.tar.gz`, the asset of  
the pre-release `cloud-toolchain` on pannous/wap, which `.github/workflows/cloud-toolchain.yml` builds and  
`scripts/cloud-toolchain.sh` installs:  

- `/opt/wap-toolchain/warp/`: warp, its wasmtime library (`lib/libwarp_wasmtime.so`, which the native wap links) and  
  `wap`, a host that runs wap's modules until the tests build the tree's own native wap (test/wap/compile.sh)  
- `/opt/wap-toolchain/wasmtime/`: the wasmtime command (scripts/lib/wap-host.sh)  
- `/opt/wap-toolchain/wabt/`: wasm2c from wabt's source at `WABT_COMMIT`, with its runtime and headers  
- `/opt/wap-toolchain/llvm/bin/llvm-dwarfdump`: from LLVM's release at `LLVM`, as test_debug reads a debug module's  
  line table with it and LLVM before 19 reads no module with wasm GC types (Ubuntu 24.04's apt gives 18)  
- `/opt/wap-toolchain/binaryen/`: wasm-merge and wasm-opt from binaryen's release at `BINARYEN`, for `wap build --wasm`  
- `/opt/wap-toolchain/lean/`: lean from its release at `LEAN`, only the command, its shared libraries and the Init  
  library a bare `lean file.lean` reads, as test_lean_export checks what `wap verify --lean` writes  
- `/opt/wap-toolchain/python/`: Pillow's wheel at `PILLOW` for Ubuntu 24.04's python3, which test_png writes and reads  
  pictures with; a path file `wap-toolchain.pth` in python3's site folder names it  
- `/opt/wap-toolchain/bin/`: rsync, time and ssh-keygen from Ubuntu 24.04, with every library they link beyond the C  
  library in `/opt/wap-toolchain/lib/`, where each finds it; the workflow stops on a library linked from anywhere else.  
  `/usr/bin/time`, where test_self measures, links to this time on a box without one  
- `/opt/wap-toolchain/bin/cc`: clang, as wap's C is gnu23, which Ubuntu's gcc lacks  
- `/opt/wap-toolchain/warp/wap-seed/`: the seed `wap-seed.lock` names, never in the archive  
- `/etc/profile.d/wap-toolchain.sh`: those folders on PATH for every login shell  

Each part is installed once. A second run checks them (a box whose snapshot lacks a part the archive now has  
installs the archive anew) in a hundredth of a second and fetches only a seed the  
checkout's lock changed. clang is required: a box without it takes it from apt or fails. rsync, binaryen, time and  
openssh-client come with the archive; apt is asked only for one still missing, and where the box's network reaches no  
Ubuntu mirror a `cloud-toolchain: WARNING` line names it with apt's own reason, which a cloud run's report.md shows  
first.  

## The environment's setup script  

The setup script runs before any checkout, so it fetches the script from the release, where the workflow publishes  
it beside the archive (raw.githubusercontent.com is outside the default network; github.com release downloads are  
inside it):  

```bash
set -euo pipefail
curl -fsSL --retry 3 https://github.com/pannous/wap/releases/download/cloud-toolchain/cloud-toolchain.sh -o /tmp/cloud-toolchain.sh
bash /tmp/cloud-toolchain.sh
```

It takes about 12 s, far inside the 5-minute budget a snapshot needs. It is idempotent, and it fails loud: any  
download, unpack or required package that fails stops it with a `cloud-toolchain:` line and a nonzero status. The  
snapshot keeps `/opt` and `/etc/profile.d`, so a session started from it has `wap`, `wasm2c`, `wasmtime` and `cc` on  
PATH: Claude's shell starts from the login profile, as it does for the image's own `/etc/profile.d/bun.sh`.  

## Each run  

The seed follows the checkout's `wap-seed.lock`, which changes more often than a snapshot does. The first line of  
a routine prompt's work, run in the checkout, fetches the seed when the lock moved, and also installs the whole  
toolchain when the box has no snapshot:  

```bash
bash scripts/cloud-toolchain.sh "$PWD"
```

A shell started before the install reads PATH with `. /etc/profile.d/wap-toolchain.sh` before each command, since  
each tool call starts its own shell.  

## Measured  

On a 4-core x86_64 box with 15 GB of memory (Ubuntu 24.04; clang 18, cmake and ninja present; no rsync, wasmtime or  
wabt; apt mirrors unreachable):  

| step                                        | time    |  
|---------------------------------------------|---------|  
| toolchain and seed, fresh                   | 12 s (3 s without the apt attempt for rsync) |  
| seed only, the lock moved                   | 0.6 s   |  
| a run with everything installed             | 0.01 s  |  
| without the archive: wasmtime and warp downloads | 2 s |  
| without the archive: wabt cloned and built  | 25 s    |  
| without the archive: seed fetched           | 1 s     |  
| the first test of a tree: wap0, wap1, the tools beside the tree's native wap, the native wap | 7.5 min (65 s, 134 s, 240 s, 14 s) |  
| the same test again                         | 3.4 s   |  

The toolchain is no longer what a run waits for. A tree's first test builds its compiler and the tree's native wap  
from the seed, and that build is the start-up cost of every run, whatever the toolchain.  

## When the archive is built again  

The workflow runs by hand, and on a push that changes it or the script. A new archive follows a change of a pin in  
the workflow: `WABT_COMMIT` (with windows.yml's), `WARP` (when wap links a newer warp's wasmtime library) or  
`WASMTIME` or `LLVM`. A new seed never needs one. After a new archive, an environment takes it at its next snapshot; the  
snapshot is rebuilt when the setup script changes, and about weekly.  
