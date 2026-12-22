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
Just begun: wean does not run Lean programs yet.  
1. **Kernel**, in progress ([kernel](kernel)): a checker of the declarations Lean exports ([lean4export](https://github.com/leanprover/lean4export)), its verdicts compared with those of Lean's own kernel  
2. Runtime and WebAssembly backend for Lean's core  
3. Parser, with Lean's extensible syntax and macros  
4. Elaborator  
5. The compiler's own source moves to Lean's syntax, piece by piece  

The steps and why they come in this order: [notes/plan.md](notes/plan.md). The counts of Lean's files that parse, elaborate and run alike: [notes/progress.md](notes/progress.md).  

Until step 5 the compiler's source ([wap](wap)), its library ([lib](lib)) and its tests ([test](test)) are those of wap, described in [wap's wiki](https://github.com/pannous/wap/wiki).  

## License  
What comes from wap is under the GNU AGPL v3 or later, as [wap](https://github.com/pannous/wap) is. The kernel follows the sources of [Lean 4](https://github.com/leanprover/lean4), which are under the Apache License 2.0. wean is a project of its own, not affiliated with the Lean FRO.  
