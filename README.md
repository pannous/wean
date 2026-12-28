# wean  

**Lean 4, self-hosted and compiled through WebAssembly instead of C**  
<!-- Other potential names:  vale, wade, Wage, wage, wail, wake, waler, Wales, walk, wall, wane, ware, wave, weal, whale, wile wallie waf? wag waft, waif -->  
<!-- wax way warrant waw 𐪅 ! ﻭ و ﻮ ࢱ ܘ  waver waft waka wadi warbler 🐦 wawa 💦 💧 🌊 🌢 🜄 -->  
<!-- 𓈞 well 𓈟 well wag wat watt wand 🪄 𓂦  -->  
<!-- ω  Ⲱ 𓅳 𐤅 ו ܘ ﻭ ﻭ ወ 𓅱= hUhn  ω 𓍢 乌 wū 𒑱 𒉿 𒉼 无 (旡) wu ø 毋 (母, ⺟) wu 巫 witch 乌 ω ὠ ὡ ῶ ὦ ὥ ᾠ Ω Ὠ Ὡ Ω͂ Ὦ Ὥ  -->  
<!-- 𐒓 𐡅 𐡥 𐢈 𐣥 𐩥 𐪅 𐫇 𐭅 𐭥 𐮅 𐺤 𐼇 𐼴 𐽳 𐾶 𐾷 𐿥 -->  
<!-- **WebAssembly language**    weal vs wheal   wale / wail vs whale ≈ wile while  wane vs vane -->  
<!-- ware WebAssembly reasoning -->  
<!-- wave WebAssembly ...  -->  
<!-- W∃∀L  ⩖∃∀⌊ ω∃∀𝓁 𝗐∃∀𝗅  ∃∀  ∃∀  ∃∀  ∃∀  𝕨∃∀𝕝   𝔴∃∀𝔩  𝖜∃∀𝖑    common weal = wealth ++  weal ≈ real uwu ;) -->  

wean is to be a completely compatible [Lean 4](https://github.com/leanprover/lean4): kernel, elaborator and compiler, written in its own language and compiled to Wasm GC. In the end all of Lean's own `.lean` files compile with it.  

It started as a copy of [wap](https://github.com/pannous/wap), a self-hosted language with its own proof kernel and WebAssembly emitter. From wap's seed the syntax and the kernel change step by step until they are Lean's, and at every step wean still compiles itself.  

## What holds  
- **Lean is the specification.** The source and the answers of Lean 4.34.1 decide every question of syntax, typing, reduction and naming.  
- **Compatible means the same verdict.** What Lean accepts, wean accepts; what Lean refuses, wean refuses. A theorem that wean accepts and Lean refuses is the worst bug.  
- **No shortcuts to a verdict.** The installed `lean` is only the oracle that tests compare with. An unsupported form is refused loudly, never skipped or taken as proven.  

## Certificates: proven once, never proven again  
A certificate says: this statement follows from these axioms, and both wean's kernel and Lean's own accepted a proof of it. wean's `lean` looks a theorem up by its statement, whatever its name, and skips the proof:  

```lean
-- Known.lean
theorem mine (a b : Nat) : a + b = b + a := by omega
#print axioms mine
```

```bash
curl -fLO https://github.com/pannous/wean/releases/latest/download/certificates-4.34.1.index
curl -fLO https://github.com/pannous/wean/releases/latest/download/certificates-4.34.1.index.sig
lean --certificates=certificates-4.34.1.index Known.lean
```

- **547,954 theorems are there already**: all of Lean's library, of eight packages and of Mathlib, each checked by both kernels, which differ in none.  
- **It saves the time of proving**: Lean's `Init/Data/BitVec/Lemmas.lean` takes 4.5 seconds instead of 22, with 937 proofs from certificates; official Lean, which proves on several cores at once, takes 6.  
- **You see whose word it is**: an index counts only with wean's signature. The number of proofs taken is printed, and `#print axioms` names each certificate, in official Lean too. Nothing taken from a certificate passes for a proof that was checked here.  
- **You choose whom to trust**: nobody, by leaving the option away; wean's private key; or, with `--benevolent`, anyone of good will, by a key that is [public on purpose](notes/benevolent-trust.md).  
- **You can write your own**: `--write-certificates=<file>` records what the kernel has checked, `--own-certificates=<file>` reads it back.  

More: [what a certificate says](notes/certificates.md), [how `lean` uses it](notes/certificates-in-lean.md), [the library of certificates](notes/certificates-library.md).  

## Status  
wean runs Lean: Lean 4.34.1's own frontend, unchanged, compiled by wean to WebAssembly, on a kernel and runtime of wean's own.  
1. **Kernel**: the verdict of Lean on all 4.8 million declarations of Lean's library  
2. **Compiler and runtime**: no C is emitted; the only C is the host, [host.c](host/host.c). wean builds itself, `lake` and Lean's whole library without an installed Lean; plugins and precompiled modules run compiled  
3. **Lean's tests**: 3734 of 3749 files answer as Lean's; five differ, four of them for the machine they ran on, ten are left out as Lean leaves them out  
4. **Packages**: batteries, aesop, proofwidgets and five others build with wean's `lake`; 671 of 674 files alike, three left out; of Lean's 111 tests of Lake and packages 102 are alike, three need C on Lean's objects, six are left out as Lean leaves them out  
5. **Not done**: C code that works on Lean's own objects is refused; `lean` and programs that import it hold at most 16 GB, other programs 4 unless they are linked with `-m64`; one file is elaborated on one core, so what Lean spreads over several takes up to four times as long, though the computing is 0.8 to 1.4 times Lean's; downloads are for Macs with Apple chips or Intel processors and for Linux on x86_64 and arm64  
6. **In progress**: wean's own parser, which reads all of Init, Std and Lean  

`lake env lean --write-image=Mathlib` prepares Mathlib once (5.7 GB on disk, 64-bit only); after that `import Mathlib` takes about 6 s instead of 15.  

Programs have addresses of 32 bits, which is faster. One that needs more than 4 GB asks for 64 in its lakefile: `moreLinkArgs = ["-m64"]`. Lean's own lake reads that too.  

Download: [releases](https://github.com/pannous/wean/releases). The counts: [notes/progress.md](notes/progress.md).  

## License  
What comes from wap is under the GNU AGPL v3 or later, as [wap](https://github.com/pannous/wap) is. The kernel follows the sources of [Lean 4](https://github.com/leanprover/lean4), which are under the Apache License 2.0. wean is a project of its own, not affiliated with the Lean FRO.  
