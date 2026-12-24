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

It starts as a copy of [wap](https://github.com/pannous/wap), a self-hosted language with its own proof kernel and WebAssembly emitter. From wap's seed the syntax and the kernel change step by step until they are Lean's, and at every step wean still compiles itself.  

## What holds  
- **Lean is the specification.** The source and the answers of Lean 4.34.1 decide every question of syntax, typing, reduction and naming.  
- **Compatible means the same verdict.** What Lean accepts, wean accepts; what Lean refuses, wean refuses. A theorem that wean accepts and Lean refuses is the worst bug.  
- **No shortcuts to a verdict.** The installed `lean` is only the oracle that tests compare with. An unsupported form is refused loudly, never skipped or taken as proven.  

## Status  
wean runs Lean: Lean 4.34.1's own frontend, unchanged, compiled by wean to WebAssembly, on a kernel and runtime of wean's own.  
1. **Kernel**: the verdict of Lean on all 4.8 million declarations of Lean's library  
2. **Compiler and runtime**: no C is emitted; the only C is the host, [host.c](host/host.c)  
3. **Lean's tests**: 3734 of 3749 files answer as Lean's; five differ, four of them for the machine they ran on, ten are left out as Lean leaves them out  
4. **Packages**: batteries, aesop, proofwidgets and five others build with wean's `lake`; 671 of 674 files alike, three left out  
5. **Not done**: C code that works on Lean's own objects is refused; one program holds at most 4 GB; elaborating with tactics takes 1.5 to 1.7 times as long as Lean  
6. **In progress**: wean's own parser, which reads all of Init, Std and Lean, and [certificates](notes/certificates.md)  

Download: [releases](https://github.com/pannous/wean/releases). The counts: [notes/progress.md](notes/progress.md).  

## License  
What comes from wap is under the GNU AGPL v3 or later, as [wap](https://github.com/pannous/wap) is. The kernel follows the sources of [Lean 4](https://github.com/leanprover/lean4), which are under the Apache License 2.0. wean is a project of its own, not affiliated with the Lean FRO.  
