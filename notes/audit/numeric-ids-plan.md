# Numeric ids, keys as records, facts as an enum  

A plan, no code. It covers findings 3 and 7 of notes/audit/review-2026-12.md and the `declaring` memo.  
The shares below are the review's, read at 5e0f933cd; step 0 reads them again on main before anything is built.  

## What is slow  

- A definition's key is a text, `"151#56 add (int, int) -> int"`, joined again at each of the 110 uses of  
  `place_key` in 27 files: place_key 5.1% of a self-compile, joined(text) 3.9%, and the largest single site whose  
  allocation starts a collection.  
- The text is then hashed and compared byte by byte in every map that holds definitions: text keys 3.4%,  
  equal(text) 4.6%, hashed(text) 2.1%. 19 `map<text, TypedFunction>` in core/analyze/terms.wap alone.  
- `instances_keyed(s.functions)` builds such a map anew at 14 places, while `s.instances` holds the same functions.  
- core parses keys back into their parts: `unplaced`, `definer_keyed`, `numbered_in`, `key_word`.  
- A fact's name is a text compared fact by fact (`fact_of` 6.0%, 250 uses); 44 of the names are text constants in  
  core/stage.wap, five more are cases of `enum Fact` in core/bindings.wap. Writing one fact makes six objects.  
- `declaring(records, name)` scans every record's cases for a name.  

## The shape  

1. **A definer's id is an int.** Today it is the text `file#count`. It becomes the file's number and the count in one  
   int; nothing else about how ids are given changes, so a module read twice still gets the same ids.  
2. **A key is a record, its text made only for printing.** `class Key { definer: int; name: text; signature: int }`,  
   the signature being the type's place in `TYPES.terms`, 0 where there is none. `place_key` gives the record's int id,  
   numbered once where the defining name is written (an instance's at `instance_added`), and kept as a fact on that  
   name. The text form stays exactly as it is, made by one function for messages, exports, certificates and the  
   kernel's constant names.  
3. **Maps of definitions are keyed by the id.** `s.instances`, the `by_key` maps, the emitter's placed functions and  
   globals, the effects join's maps. One `s.by_instance`, kept by `instance_added`, replaces `instances_keyed`.  
4. **Keys are parsed only at the boundary.** `unplaced`, `definer_keyed` and `numbered_in` leave core for the places  
   that meet another tool's numbering: extensions/lasting.wap, extensions/wasm/modules.wap, prove/certificates.wap.  
   `key_word` stays in the kernel, which shows names.  
5. **Every fact name is a case of one `enum Fact`** in core/stage.wap, compared as a number. A fact is a pair of its  
   case and its value; `with_facts_of` makes one Meta for all the facts it carries. Packed nodes and compiled modules  
   keep writing the case's text, so nothing stored changes.  
6. **`Records` holds its cases by word id**, filled where a record is declared; `declaring` is one lookup.  

The kernel keeps its text names: certificates, the Lean export and `kept_declarations` are keyed by them, and a  
changed name would make every certificate stale. core stops looking constants up by name where it holds the  
TypedFunction: the function keeps its constant's id.  

## Steps, each landed and measured on its own  

| step | what | lines | expected |  
| --- | --- | --- | --- |  
| 0 | fresh profile of main; the list of readers that rely on a written name sharing its definer's id (`name_for`) | 0 | the numbers below, corrected |  
| 1 | definer id as int | ±0 | small; makes 2 possible |  
| 2 | key record and id; `place_key` an int; maps by id; `s.by_instance` | about −18 | about 8% |  
| 3 | parse-back functions to the boundary | about −8 in core, +8 outside | 0 |  
| 4 | fact names as cases of `Fact`, a fact a pair, one Meta per carry | ±0, 44 constants become cases | part of fact_of's 6%, fewer live objects |  
| 5 | `Records` cases by word id | +2 | case_declared 1.1% |  

Together the review reads 12 to 14% of a self-compile. Steps 2 and 4 touch most files of core/analyze and core/emit,  
so they land on a day the fleet is quiet, each in one piece, with `wap rename` for the words that stay.  

## Risks  

- **Stored keys.** Warm packs, compiled modules, certificates and lasting values hold key texts. The text form is  
  unchanged and made by one function, so they stay valid; test_native, test_library and a certificate check  
  (`wap verify` over the types module: every certificate a hit) are the gate of step 2.  
- **Shared ids.** `name_for` writes a dispatcher's or a λ's name with its definer's id, told apart by the word. With  
  an int id per defining name they need ids of their own; step 0 lists who reads the sharing (`case_declared`  
  compares DEFINER facts).  
- **The seed rule.** No new types word is needed: an enum with text values and int-keyed maps are in the seed.  
- **Messages.** No key is ever printed to a user; a test that shows one would be an intermediate test.  

## Decisions wanted  

1. The id of a key: a counter at the place the name is written (recommended: one fact read, no arithmetic on  
   widths) or the definer's id and the signature's place packed in one int (no counter, a width limit).  
2. Order: keys first, then facts (recommended, the larger gain first), or facts first.  
3. One `enum Fact` in core/stage.wap for every stage's facts (recommended: one name space, as today's constants), or  
   one enum per stage.  
