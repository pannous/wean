# Term presentation  

Application structure belongs to `kernel.terms`: `head` finds the callee and `arguments` returns its arguments in source order. Renderers map those terms to their own syntax. Lean uses explicit constants, quoted names and parentheses; diagnostics use wap notation, omit unused binder names and recognize type formers. `type_text` adds compiler type notation and delegates remaining terms and universes to `kernel.show`.  

A shared syntax renderer would conflate these contracts. Sharing structural decomposition preserves them. Decomposing an application once and mapping its arguments avoids rebuilding an application prefix for each argument.  

# Kernel dependencies  

The trusted theory consumes terms, environments, computation and checking. Compiler forms and surface forms describe Node patterns; opcodes describe Wasm encoding. These are separate dependencies even though their paths share `kernel/`.  

`primitives.wap` joins Wasm signatures and instructions with semantic row names, text operations and the maximum whole numeral. `compute.wap`, `counting.wap` and `numbers.wap` consume that semantic vocabulary. Moving primitives directly into the emitter would make trusted theory depend on emission.  

A dependency split first extracts the shared semantic operation vocabulary into a neutral module with no opcode dependency. The trusted kernel and emitter both import it. Compiler forms belong in a compiler representation module shared by lowering, analysis and emission; opcode encoding and primitive instruction tables belong with emission. The path change must update types/rules imports, seed packaging, source identity and trust manifests together. Presentation can remain outside the trusted checker without exporting diagnostic strings to Lean.  
