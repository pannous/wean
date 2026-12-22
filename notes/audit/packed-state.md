# Packed state and theorem trust  

A packed file has one codec: `extensions/warm.wap` supplies `file_entry` and  
`file_brought`. Both `warm_state` / `entry_brought` and  
`extensions/wasm/modules.wap`'s `module_section` / `module_brought` use it.  
`extensions/packed.wap` supplies the common Node encoding. Sharing a container  
dispatcher would not remove a second representation or codec.  

The containers have distinct responsibilities:  

| Container | Payload and consumer |  
|---|---|  
| Warm state | Operated and declared files, standard word lookup, lowered modules, source numbering, and separately packed placed files. `warm_brought` restores compilation state. |  
| Module wap section | Exported function/global stubs, carried source files, and kernel declarations. `module_brought` restores a module's language interface; its wasm supplies executable exports. |  

`compiler.wap` embeds both `types.wasm` and `warm.packed`. The held types module  
supplies GC runtime exports. `extensions/wasm/library.wap`'s `library_file`  
selects source for the types module itself or when no library is held. The  
compiler's native command passes no held library; the warm command operates  
the source with `NATIVE_MEMORY.files` placed, and retains those distinct files  
under `<placed>`. Native compilation needs these memory implementations rather  
than the GC module's foreign stubs. The common file codec applies to both.  
Merging the embedded artifacts alone does not eliminate these distinct inputs.  

The observable contract includes compilation without adjacent source, in both  
GC and native modes. `test/wap/test_native.sh` contains outcomes for a  
source-free seed compiling hello, importing a library module, and building a  
native executable. These are acceptance criteria for any representation change,  
not evidence that a new representation is necessary.  

## Judgment and trust boundaries  

New obligation proofs use `prove/check.wap`'s `obligation_proved`, then  
`prove/laws.wap`'s `statement_proved`, then `kernel/typing.wap`'s `declared`.  
Carried declarations use `core/analyze/terms.wap`'s `carried_entered`, which also  
calls `declared`. Sharing that entry point does not mean imported proofs receive  
the same check: the declaration kind and payload matter.  

`extensions/typed_cache.wap`'s `declaration_added` writes a theorem marker and  
axiom names without its proof. `kind_read` reads that marker as `Axiom`.  
`modules.wap`'s `kernel_entry` supplies an empty axiom list to this writer;  
`carried_brought` registers theorem-marked names in `TYPES.theorems`.  
Consequently, `carried_entered` checks the imported statement as an axiom, not  
as a theorem with a proof. The benevolent trust model deliberately trusts the  
producer's attestation that the proof was checked. Omitting rechecking is not  
itself a soundness defect or duplicate verification to remove. The kernel records  
an imported axiom's self-dependency; this source path does not establish an  
axiom-free false proof.  

Signed persisted declarations have a separate contract: `declarations_unpacked`  
uses `taken` or `certified`, and `kept_declarations_taken` selects declarations  
beside a signed certificates file. Certificate lookup checks the kernel hash,  
statement digest, available axioms, and dependency hashes. The ordinary module  
import path does not show that certificate validation. A source audit establishes  
this difference, not a demonstrated exploit. Trusted certificate reuse preserves  
the distinction between accepting an attestation and checking a proof afresh.  

The old proved-line and law-pattern channels are absent from the source; the  
board's `one-discharge-channel` item is Done. A future trust change needs an  
outcome probe across module import and obligation discharge, preserving declared  
axioms, legitimate compiled laws, seed compatibility, and the kernel check.  
