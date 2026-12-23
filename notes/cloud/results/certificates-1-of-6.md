# certificates: part 1 of 6: not started, Mathlib's built files cannot be fetched  

wean 1fa255a, main 5cdfff1, Linux x86_64. 0 theorems checked, 0 records, so there is no records branch.  

## What stopped it  

**cache.mathlib.org:443** is refused: the network policy of the cloud environment answers 403 to CONNECT, for every connection of `lake exe cache get` and for a plain curl.  

- The policy is "limited" and lists github.com and pannous.com only. `cache.mathlib.org` is to be added to the environment's allowed hosts.  
- What went before it works: Mathlib is cloned at v4.34.1 with the revision the script expects, its packages come from GitHub, `cache` is built. It then asks for 8908 files.  

## What would stop it next  

**zstd** is not on the box, and apt cannot bring it: archive.ubuntu.com and security.ubuntu.com do not resolve there. `test/certificates/library.sh` packs the records with it only after all checking, and does not look at whether that worked: from reading the script, not from a run, a whole part would be checked, no `.tar.zst` written, and the exit still 0. The records themselves would stay in `data/certificates/<name>/`.  

- Node 22, which is on the box, has zstd in its zlib. Or cloud-toolchain.sh brings the command.  
- The script could ask for zstd at its start and check the pipe's result.  

## Changes to test/certificates/library.sh  

None.  

## The checks of section 2  

Still running when this was written.  
