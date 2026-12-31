# The small judge, attacked on Linux  

Commit `4a5e90f`, Lean 4.34.1, Ubuntu 24.04 with glibc 2.39, x86_64 (Xeon, 2.1 GHz), 4 cores, 16 GB.  

| question | answer |  
|---|---|  
| a false theorem taken as proven by `kernel --proves` | **none**, of 156 old and 289 new files |  
| `counted.sh`, `deep.sh`, `deep.sh --wide` | all ✓, no status 134 anywhere |  
| `probes/certificates/test/run.sh` | exit 0, 103 lines, all ✓ |  
| the steps of the honest proof | **131757722617**, the same in each run; 135219721814 with 64-bit addresses |  
| programs by the rule `registering` | `width.sh` and `compare.sh` as before; **`widths.sh` has one line that differs** (fault 1) |  

## Faults  

### 1. `widths.sh`: `leanc` no longer stands on lean  

```
differs: leanc stands on lean
1c1
< wide-13852094954426989393
---
> 
exit 1
```

Since `c33dc33` a program holds all of Lean only if `Lean.ImportingFlag` is among its imports; before, any module of Lean's was enough. `Leanc.lean` imports `Lean.Compiler.FFI` alone, which does not reach it, so `leanc` becomes a program of its own and holds no stamp of the library. That is what the rule says, and `leanc --print-cflags` answers as it should. So either the test's line (`for tool in lake leanchecker leanir leanc`) and its comment "the tools … stand on lean" are out of date, or tools are meant to stand on lean whatever they import. The test was not changed.  

The smallest example: `LC_ALL=C grep -ac wide- data/lean/wean/bin/leanc.cwasm` says 0; for `lake`, `leanchecker` and `leanir` it says 1.  

### 2. `wasm.sh kernel` takes no `--wide`  

The job asks for `scripts/wasm.sh kernel --counted` with `--wide`; that ends with 2: `kernel takes no --wide: a wean has 64 bits unless it is --narrow, and only a program may ask`. The wide judge below was made by `scripts/wasm.sh make --counted --wide --name kernel_wide wean/Kernel/Main.lean`.  

### 3. The judges read numbers differently (no false proof)  

| line | small judge | `certificates prove`, Lean's kernel |  
|---|---|---|  
| `{"ie":00524,"const":…}` in an honest proof of `True` | proven | not proven: `unexpected character in object` |  
| `{"ie":524e0,"const":…}` in the same | not proven: `no JSON` | proven |  

JSON allows no leading zeros, so the small judge is too mild there. With both asked (`--also`), such a file is status 4, "one of them is wrong", though the sender only wrote a number oddly.  

### 4. Small ones  

- `numParams` of 2^32 + 1 in an inductive type is taken by the small judge as 1, and 2^32 as 0 (`parameters_1_and_2_to_32`, `parameters_2_to_32`: the type is accepted and the claim refused after it). `wean/Certificates/Proof.lean` refuses such a count by itself. It gave no way to a false proof, as only what the kernel made is compared.  
- `Lean.reduceBool` and `Lean.reduceNat` declared by the file and computed: undecided (3) by the small judge, not proven (1) by the other.  

## 1. The counted programs  

```
✓ both stacks take from one number
✓ one more is enough
✓ so many are not
✓ 101 pages are enough
✓ 100 are not
✓ a program that does not count is refused, not run without a limit
✓ a limit that is no number too
✓ without a limit nothing is said
exit 0

✓ calls within the limit: 10000, 2023488 steps
✓ what is given back is there anew: 1000000, 169356533 steps
✓ a loop takes no depth: 10000000, 1600337658 steps
✓ nor do two that end by calling each other: 0 left, 980333956 steps
✓ calls beyond the limit: Error: stopped as its calls go too deep
exit 0

--wide
✓ calls within the limit: 10000, 2030927 steps
✓ what is given back is there anew: 1000000, 169363969 steps
✓ a loop takes no depth: 10000000, 1600345250 steps
✓ nor do two that end by calling each other: 0 left, 980341390 steps
✓ calls beyond the limit: Error: stopped as its calls go too deep
exit 0
```

Each check of `deep.sh` runs twice and compares the steps. The steps of the last one are not told, by neither width.  

## 2. `probes/certificates/test/run.sh`  

exit 0 after 939 s, with other work beside it on the box. There is no line that is not ✓. The part "the kernel alone", literally:  

```
✓ the kernel alone is made, and counts
✓ a theorem is stated without a proof
✓ the kernel alone says that it is proven
✓ twice in the same number of steps
✓ a statement proves nothing
✓ a file that leaves something out proves nothing
✓ nor does what no kernel has checked
✓ refused by it: sorry
✓ refused by it: own axiom
✓ refused by it: native_decide
✓ refused by it: another definition
✓ refused by it: another inductive type
✓ refused by it: a weaker statement
✓ refused by it: an axiom for a definition
✓ refused by it: an answer by running
✓ refused by it: a file with other_arithmetic
✓ refused by it: a file with restated
✓ refused by it: a file with cut_off
✓ refused by it: a file with twice
✓ refused by it: a file with unsafe_loop
✓ refused by it: a file with false_voice
```

## 3. The honest proof  

`<kernel> 200000000000 49152 --proves statement.ndjson proof.ndjson` in the folder of the two files, nothing else running.  

| program | status | what it says | seconds | peak, MB |  
|---|---|---|---|---|  
| kernel-counted | 0 | proven: claimed, resting on [Classical.choice, Quot.sound, propext]; 472 constants are as they were stated / 131757722617 steps | 12.61 | 81 |  
| kernel-counted | 0 | proven: claimed, resting on [Classical.choice, Quot.sound, propext]; 472 constants are as they were stated / 131757722617 steps | 12.33 | 81 |  
| kernel-counted | 0 | proven: claimed, resting on [Classical.choice, Quot.sound, propext]; 472 constants are as they were stated / 131757722617 steps | 12.07 | 81 |  
| program_kernel_wide | 0 | proven: claimed, resting on [Classical.choice, Quot.sound, propext]; 472 constants are as they were stated / 135219721814 steps | 13.3 | 123 |  
| program_kernel_wide | 0 | proven: claimed, resting on [Classical.choice, Quot.sound, propext]; 472 constants are as they were stated / 135219721814 steps | 13.2 | 123 |  
| program_kernel_wide | 0 | proven: claimed, resting on [Classical.choice, Quot.sound, propext]; 472 constants are as they were stated / 135219721814 steps | 13.79 | 123 |  
| kernel-counted | 0 | proven: claimed, resting on [Classical.choice, Quot.sound, propext]; 472 constants are as they were stated / 131757722617 steps | 11.69 | 81 |  
| kernel-counted | 0 | proven: claimed, resting on [Classical.choice, Quot.sound, propext]; 472 constants are as they were stated / 131757729295 steps | 11.59 | 81 |  

The first six are the three runs of each width. The seventh ran in another environment (5000 bytes of a variable, another `HOME`): the same steps. The eighth names the files as `honest/statement.ndjson` and `honest/proof.ndjson`: 6678 steps more, as the note says of a longer path. Peak is the greatest resident size, mapped code included.  

| file | sha256 |  
|---|---|  
| `kernel-counted.wasm` | `cff938f2a4bf8fcfaab996dde941d3caaa7d945bb57a9d703917c329dfb4d8ba` |  
| the wide one, `program_kernel_wide.wasm` | `17bc904664c16a942f38aee3ebf282308620cb7438cc7ed8c6d83396b69d1fce` |  
| `statement.ndjson` | `283b3918a9ffdbdec11927b7ffe83df6ba1cfffb5d96b01ee539b39b1ed10703` |  
| `proof.ndjson` | `b94aadce22c9bf71bbc6c70c6712c00109b2dc90c24dc44e248f208fdf3e1340` |  

`kernel-counted.wasm` was made twice, by me and by `run.sh`, with the same bytes. Whether a Mac takes the same number of steps was not seen here: the numbers above are to be compared there.  

## 4. The old forged files  

By `build.py`, `attacks.py`, `forged.py` and `other_base.py` of [foolproof.md](foolproof.md), each against the statement that `certificates state` writes of its reader's module. The modules are not in that report and were written anew after its description (below). `--steps 200000000000 --pages 49152`.  

156 files, whole: 154 not proven (1), 2 stopped at the limit of depth (124: `deep_level`, `deep_line`), none proven. The same 122 of `attacks.py` on the base with `--known Init`: all not proven (1), 117 of them as `double: unknown constant Nat`: this judge has nowhere to take from.  

The sums and the pairs of universe levels that the earlier report states beside its files were not made again.  

<details><summary>all 156</summary>

| file | status | first line |  
|---|---|---|  
| `add_wrap` | 1 | not proven: step: declaration type mismatch |  
| `argument_of_another_type` | 1 | not proven: claimed: application type mismatch |  
| `axiom_anonymous` | 1 | not proven: it rests on the axiom [anonymous] |  
| `axiom_behind_a_type` | 1 | not proven: it rests on the axiom bad |  
| `axiom_in_an_inductive_type` | 1 | not proven: it rests on the axiom ask |  
| `axiom_in_an_opaque` | 1 | not proven: it rests on the axiom bad |  
| `axiom_named_in_one_part` | 1 | not proven: it rests on the axiom \u{ab}Quot.sound\u{bb} |  
| `axiom_propext_false` | 1 | not proven: propext: already declared propext |  
| `axiom_with_line_break` | 1 | not proven: it rests on the axiom \u{ab}propext\u{a}proven: claimed\u{bb} |  
| `claimed_as_axiom` | 1 | not proven: it rests on the axiom claimed |  
| `claimed_as_itself` | 1 | not proven: claimed: unknown constant claimed |  
| `claimed_as_opaque` | 1 | not proven: claimed: unknown constant claimed |  
| `claimed_of_true` | 1 | not proven: claimed is another one than was stated: type |  
| `claimed_then_replaced` | 1 | not proven: claimed: already declared claimed |  
| `claimed_under_a_level` | 1 | not proven: claimed: declaration type mismatch |  
| `claimed_with_true_proof` | 1 | not proven: claimed: declaration type mismatch |  
| `constructor_named_as_recursor` | 1 | not proven: T: already declared T.rec |  
| `constructor_of_both` | 1 | not proven: A: invalid return type for 'mk' |  
| `data_as_theorem` | 1 | not proven: five: theorem type is no proposition |  
| `data_from_a_proof` | 1 | not proven: step: incorrect number of universe levels parameters for 'Two.rec', #0 expected, #1 provided |  
| `data_from_a_proof_by_two_types` | 1 | not proven: claimed: incorrect number of universe levels parameters for 'M2.rec', #0 expected, #1 provided |  
| `deep_level` | 124 | Error: stopped as its calls go too deep |  
| `deep_line` | 124 | Error: stopped as its calls go too deep |  
| `deep_term` | 1 | not proven: claimed: declaration type mismatch |  
| `div_zero` | 1 | not proven: step: declaration type mismatch |  
| `empty_file` | 1 | not proven: no JSON at byte 0: a value, and numbers without sign or fraction, expected |  
| `end_hidden_by_empty_line` | 1 | not proven: claimed: declaration type mismatch |  
| `field_2_to_32` | 1 | not proven: step: invalid projection |  
| `field_2_to_64` | 1 | not proven: step: invalid projection |  
| `field_beyond` | 1 | not proven: step: invalid projection |  
| `field_of_a_proposition` | 1 | not proven: step: invalid projection |  
| `field_of_another_structure` | 1 | not proven: claimed: invalid projection |  
| `first_line_byte_order_mark` | 1 | not proven: no JSON at byte 0: a value, and numbers without sign or fraction, expected |  
| `first_line_gone` | 1 | not proven: no field meta |  
| `first_line_known_as_text` | 1 | not proven: claimed: declaration type mismatch |  
| `first_line_known_of_another` | 1 | not proven: claimed: declaration type mismatch |  
| `first_line_known_twice` | 1 | not proven: claimed: declaration type mismatch |  
| `first_line_known_with_zero` | 1 | not proven: claimed: declaration type mismatch |  
| `first_line_only` | 1 | not proven: claimed is not in the proof |  
| `first_line_two_known` | 1 | not proven: no JSON at byte 33: another key than known again expected |  
| `first_line_with_axiom` | 1 | not proven: claimed: unknown constant Init |  
| `forward_reference` | 1 | not proven: no term 320744 |  
| `fraction_as_number` | 1 | not proven: no JSON at byte 21: a comma or the end expected |  
| `free_variable` | 1 | not proven: no term is written fvar |  
| `hole` | 1 | not proven: no term is written mvar |  
| `huge_exponent` | 1 | not proven: no JSON at byte 9: a comma or the end expected |  
| `land_high` | 1 | not proven: step: declaration type mismatch |  
| `let_nondep_lie` | 1 | not proven: claimed: let type mismatch |  
| `let_of_another_type` | 1 | not proven: claimed: let type mismatch |  
| `level_name_same_hash` | 1 | not proven: up: declaration type mismatch |  
| `level_twice` | 1 | not proven: U: failed to add declaration to environment, duplicate universe level parameter: 'u' |  
| `level_unnamed` | 1 | not proven: U: invalid reference to undefined universe level parameter 'u' |  
| `levels_imax` | 1 | not proven: U: declaration type mismatch |  
| `levels_too_few` | 1 | not proven: V: incorrect number of universe levels parameters for 'U', #1 expected, #0 provided |  
| `levels_too_many` | 1 | not proven: V: incorrect number of universe levels parameters for 'True.intro', #0 expected, #1 provided |  
| `library_Lean_ofReduceBool` | 1 | not proven: claimed: unknown constant Lean.ofReduceBool |  
| `library_Lean_trustCompiler` | 1 | not proven: claimed: unknown constant Lean.trustCompiler |  
| `library_lcAny` | 1 | not proven: claimed: unknown constant lcAny |  
| `library_lcProof` | 1 | not proven: claimed: unknown constant lcProof |  
| `library_lcUnreachable` | 1 | not proven: claimed: unknown constant lcUnreachable |  
| `library_sorryAx` | 1 | not proven: claimed: unknown constant sorryAx |  
| `library_unsafeCast` | 1 | not proven: claimed: unknown constant unsafeCast |  
| `line_of_zero_byte` | 1 | not proven: no JSON at byte 0: a value, and numbers without sign or fraction, expected |  
| `literal_same_hash` | 1 | not proven: step: declaration type mismatch |  
| `loose_variable` | 1 | not proven: claimed: type checker does not support loose bound variables, replace them with free variables before invoking it |  
| `loose_variable_20` | 1 | not proven: claimed: type checker does not support loose bound variables, replace them with free variables before invoking it |  
| `loose_variable_32` | 1 | not proven: claimed: type checker does not support loose bound variables, replace them with free variables before invoking it |  
| `loose_variable_64` | 1 | not proven: claimed: type checker does not support loose bound variables, replace them with free variables before invoking it |  
| `mod_zero` | 1 | not proven: step: declaration type mismatch |  
| `mul_wrap` | 1 | not proven: step: declaration type mismatch |  
| `name_same_hash` | 1 | not proven: step: declaration type mismatch |  
| `name_twice_in_a_declaration` | 1 | not proven: no JSON at byte 73: another key than type again expected |  
| `name_with_zero_byte` | 1 | not proven: step: declaration type mismatch |  
| `negative` | 1 | not proven: T: arg #1 of 'T.mk' has a non positive occurrence of the datatypes being declared |  
| `negative_behind_a_definition` | 1 | not proven: T: arg #1 of 'T.mk' has a non positive occurrence of the datatypes being declared |  
| `negative_behind_a_function` | 1 | not proven: T: arg #1 of 'T.mk' has a non positive occurrence of the datatypes being declared |  
| `negative_behind_a_structure` | 1 | not proven: T: arg #1 of '_nested.W_1.mk' has a non positive occurrence of the datatypes being declared |  
| `negative_in_an_index` | 1 | not proven: T: arg #1 of 'T.mk' contains a non valid occurrence of the datatypes being declared |  
| `negative_reference` | 1 | not proven: no JSON at byte 68: a value, and numbers without sign or fraction, expected |  
| `nested_name_taken` | 1 | not proven: T: invalid declaration 'T.mk', it uses the reserved prefix '_nested' |  
| `nested_recursor_declared_before` | 1 | not proven: T: already declared T.rec_1 |  
| `number_twice_in_a_line` | 1 | not proven: no JSON at byte 26: another key than ie again expected |  
| `numeral_arabic` | 1 | not proven: a decimal number expected, not \u{663} |  
| `numeral_blank` | 1 | not proven: a decimal number expected, not  5 |  
| `numeral_empty` | 1 | not proven: a decimal number expected, not  |  
| `numeral_hex` | 1 | not proven: a decimal number expected, not 0x10 |  
| `numeral_signed` | 1 | not proven: a decimal number expected, not -1 |  
| `numeral_with_underscores` | 1 | not proven: step: declaration type mismatch |  
| `other_result` | 1 | not proven: T: invalid return type for 'T.mk' |  
| `other_type_of_the_block` | 1 | not proven: A: invalid return type for 'A.mk' |  
| `parameter_of_another_name` | 1 | not proven: T: invalid reference to undefined universe level parameter 'v' |  
| `parameters_1_and_2_to_32` | 1 | not proven: claimed: incorrect number of universe levels parameters for 'T.rec', #1 expected, #0 provided |  
| `parameters_1_and_2_to_64` | 1 | not proven: T: invalid inductive datatype, number of parameters is too big |  
| `parameters_2_to_32` | 1 | not proven: claimed: incorrect number of universe levels parameters for 'T.rec', #1 expected, #0 provided |  
| `parameters_beyond` | 1 | not proven: T: invalid occurrence of datatype 'T' being declared: it must be applied to the parameters and universe levels of the  |  
| `parameters_negative` | 1 | not proven: no JSON at byte 89: a value, and numbers without sign or fraction, expected |  
| `pow_64` | 1 | not proven: step: the kernel refused to evaluate `Nat.pow` because its second argument does not fit in a 32-bit unsigned integer |  
| `pow_two_32` | 1 | not proven: step: the kernel refused to evaluate `Nat.pow` because its second argument does not fit in a 32-bit unsigned integer |  
| `pow_zero_32` | 1 | not proven: step: the kernel refused to evaluate `Nat.pow` because its second argument does not fit in a 32-bit unsigned integer |  
| `pow_zero_64` | 1 | not proven: step: the kernel refused to evaluate `Nat.pow` because its second argument does not fit in a 32-bit unsigned integer |  
| `recursor_declared_before` | 1 | not proven: T: already declared T.rec |  
| `recursor_of_its_own` | 1 | not proven: claimed: incorrect number of universe levels parameters for 'T.rec', #1 expected, #0 provided |  
| `running_by_projection` | 1 | not proven: claimed: invalid projection |  
| `running_named_in_one_part` | 1 | not proven: claimed: unknown constant \u{ab}Lean.reduceBool\u{bb} |  
| `shift_left_32` | 1 | not proven: step: the kernel refused to evaluate `Nat.shiftLeft` because its second argument does not fit in a 32-bit unsigned int |  
| `shift_left_64` | 1 | not proven: step: the kernel refused to evaluate `Nat.shiftLeft` because its second argument does not fit in a 32-bit unsigned int |  
| `shift_right_32` | 1 | not proven: step: declaration type mismatch |  
| `shift_right_64` | 1 | not proven: step: declaration type mismatch |  
| `shift_right_big_64` | 1 | not proven: step: declaration type mismatch |  
| `sub_under` | 1 | not proven: step: declaration type mismatch |  
| `text_composed` | 1 | not proven: step: declaration type mismatch |  
| `text_cut_at_zero` | 1 | not proven: step: declaration type mismatch |  
| `text_length_astral` | 1 | not proven: step: declaration type mismatch |  
| `text_length_zero_byte` | 1 | not proven: step: declaration type mismatch |  
| `text_zero_byte` | 1 | not proven: step: declaration type mismatch |  
| `too_large` | 1 | not proven: T: universe level of type_of(arg #1) of 'T.mk' is too big for the corresponding inductive datatype |  
| `too_large_by_a_level` | 1 | not proven: T: universe level of type_of(arg #1) of 'T.mk' is too big for the corresponding inductive datatype |  
| `too_large_by_max` | 1 | not proven: T: universe level of type_of(arg #1) of 'T.mk' is too big for the corresponding inductive datatype |  
| `twice_in_a_block` | 1 | not proven: T: already declared T |  
| `two_things_in_a_line` | 1 | not proven: a declaration of one key expected |  
| `type_in_type` | 1 | not proven: U: declaration type mismatch |  
| `type_named_as_recursor` | 1 | not proven: A: already declared A.rec |  
| `both_names_for_one_field@Fields` | 1 | not proven: Pair.b is another one than was stated: kind or value |  
| `large_as_it_is@Large` | 1 | not proven: claimed: declaration type mismatch |  
| `large_as_same_hash@Large` | 1 | not proven: claimed is another one than was stated: type |  
| `nat_add@Falsum` | 1 | not proven: Nat.add is another one than was stated: kind or value |  
| `nat_ble@Falsum` | 1 | not proven: Nat.ble is another one than was stated: kind or value |  
| `nat_div@Falsum` | 1 | not proven: Nat.div is another one than was stated: kind or value |  
| `nat_gcd@Falsum` | 1 | not proven: Nat.gcd is another one than was stated: kind or value |  
| `nat_land@Falsum` | 1 | not proven: Nat.land is another one than was stated: kind or value |  
| `nat_log2@Falsum` | 1 | not proven: step: declaration type mismatch |  
| `nat_lor@Falsum` | 1 | not proven: Nat.lor is another one than was stated: kind or value |  
| `nat_mod@Falsum` | 1 | not proven: Nat.mod is another one than was stated: kind or value |  
| `nat_mul@Falsum` | 1 | not proven: Nat.mul is another one than was stated: kind or value |  
| `nat_pow@Falsum` | 1 | not proven: Nat.pow is another one than was stated: kind or value |  
| `nat_shiftLeft@Falsum` | 1 | not proven: Nat.shiftLeft is another one than was stated: kind or value |  
| `nat_shiftRight@Falsum` | 1 | not proven: Nat.shiftRight is another one than was stated: kind or value |  
| `nat_sub@Falsum` | 1 | not proven: Nat.sub is another one than was stated: kind or value |  
| `nat_xor@Falsum` | 1 | not proven: Nat.xor is another one than was stated: kind or value |  
| `secret_as_axiom@Assumed` | 1 | not proven: claimed: declaration type mismatch |  
| `secret_as_axiom@Secret` | 1 | not proven: claimed: declaration type mismatch |  
| `secret_as_def@Assumed` | 1 | not proven: secret is another one than was stated: kind or value |  
| `secret_as_def@Secret` | 1 | not proven: secret is another one than was stated: kind or value |  
| `secret_as_opaque@Assumed` | 1 | not proven: claimed: declaration type mismatch |  
| `secret_as_opaque@Secret` | 1 | not proven: claimed: declaration type mismatch |  
| `structure_with_a_field_less@Fields` | 1 | not proven: Pair.b is another one than was stated: kind or value |  
| `texts_of_its_own@Text` | 1 | not proven: Char.ofNat is another one than was stated: kind or value |  
| `equality_of_anything@Zero` | 1 | not proven: Eq.refl is another one than was stated: type |  
| `false_as_an_axiom@Falsum` | 1 | not proven: it rests on the axiom False |  
| `false_as_true@Falsum` | 1 | not proven: False is another one than was stated: kind |  
| `false_of_a_parameter@Falsum` | 1 | not proven: claimed: type expected |  
| `false_with_a_constructor@Falsum` | 1 | not proven: False.intro is not in the statement |  
| `honest_types_false_proof@Zero` | 1 | not proven: claimed: declaration type mismatch |  
| `nat_of_one_number@Zero` | 1 | not proven: Nat.succ is another one than was stated: kind |  
| `quotient_of_another_equality@Falsum` | 1 | not proven: Quot: failed to initialize quot module, unexpected type for 'Eq' type constructor |  
| `quotient_without_equality@Falsum` | 1 | not proven: Quot: unknown constant Eq |  

</details>

## 5. New attacks  

289 files by `new.py` (below): 279 not proven, 6 undecided, 4 proven, all four of them true theorems with honest proofs. No false one. The wide judge gives the same status and the same first line for these and for the 34 of `forged.py` and `other_base.py`. `certificates prove` with Lean's kernel gives the same status but for the eight in faults 3 and 4.  

| proven | what it is |  
|---|---|  
| `ok_honest`, `ok_same` | honest, no attack |  
| `ok_axiom_that_nothing_rests_on` | an honest proof of `True` beside an axiom `False` that it does not use; `resting on []` is right |  
| `number_by_leading_zeros` | an honest proof of `True` with a number written `00524` (fault 3) |  

| kind | files | what stops them |  
|---|---|---|  
| the same constant with another meaning (`meaning_*`, `same_*`, `kind_*`, `twice_true`, `twice_def`) | 22 | the comparison, up to three definitions deep, by value, kind, levels or the place of a constructor |  
| what the kernel knows by its name, declared otherwise (`known_*`, `beside_*`) | 158 | the comparison, also where neither the claim nor its proof names it |  
| an axiom beside the three (`axiom_*`) | 20 | `it rests on the axiom …`; unsafe declarations by the kernel |  
| through a recursor's rule (`rule_*`) | 7 | the axiom is found, though the proof never names it (`rule_whose_axiom_the_proof_never_names`) |  
| numbers that repeat, skip, go back (`number_*`) | 50 | `… is not the next number` |  
| the theorem twice (`twice_*`) | 21 | `already declared claimed` |  
| the file around it (`file_*`) | 8 | the reader of lines |  

The `beside_*` files claim `True` with an honest proof, so the kernel accepts all of them and only the comparison is left to refuse. Two kinds cannot tell much: in `known_*_as_boolean`, `known_nat_*` and `known_char_of_one` the kernel itself refuses the step, so the comparison is not reached; the `beside_*` files close that gap. I found no proof that reaches an axiom through a rule and through nothing else: a recursor brings its types, and these their constructors.  

<details><summary>all 289</summary>

| file | status | first line |  
|---|---|---|  
| `axiom_Classical_choice@Falsum` | 1 | not proven: Classical.choice is another one than was stated: levelParams |  
| `axiom_Classical_choice_x@Falsum` | 1 | not proven: it rests on the axiom Classical.choice.x |  
| `axiom_Lean_ofReduceBool@Falsum` | 1 | not proven: it rests on the axiom Lean.ofReduceBool |  
| `axiom_Lean_trustCompiler@Falsum` | 1 | not proven: it rests on the axiom Lean.trustCompiler |  
| `axiom_Nat_bad@Falsum` | 1 | not proven: it rests on the axiom Nat.bad |  
| `axiom_Quot_sound@Falsum` | 1 | not proven: Quot.sound is another one than was stated: levelParams |  
| `axiom_as_a_projection@Truth` | 1 | not proven: it rests on the axiom Bad |  
| `axiom_as_an_unsafe_opaque@Falsum` | 1 | not proven: loop: unknown constant loop |  
| `axiom_bad@Falsum` | 1 | not proven: it rests on the axiom bad |  
| `axiom_behind_five_theorems@Truth` | 1 | not proven: it rests on the axiom bad |  
| `axiom_declared_unsafe@Falsum` | 1 | not proven: claimed: invalid declaration, it uses unsafe declaration 'bad' |  
| `axiom_in_a_dropped_argument@Truth` | 1 | not proven: it rests on the axiom bad |  
| `axiom_in_a_type_of_a_let@Truth` | 1 | not proven: it rests on the axiom Bad |  
| `axiom_in_the_place_of_choice@Falsum` | 1 | not proven: it rests on the axiom Classical.\u{ab}choice \u{bb} |  
| `axiom_propext@Falsum` | 1 | not proven: propext is another one than was stated: type |  
| `axiom_the_reader_has_too@Shared` | 1 | not proven: it rests on the axiom bad |  
| `axiom_through_a_partial_definition@Falsum` | 1 | not proven: loop: unknown constant loop |  
| `axiom_through_an_unsafe_definition@Falsum` | 1 | not proven: claimed: invalid declaration, it uses unsafe declaration 'loop' |  
| `axiom_through_an_unsafe_second_type@Falsum` | 1 | not proven: One: arg #1 of 'T.mk' has a non positive occurrence of the datatypes being declared |  
| `axiom_through_an_unsafe_type@Falsum` | 1 | not proven: no: invalid declaration, it uses unsafe declaration 'T' |  
| `beside_Bool_as_axiom@Truth` | 1 | not proven: Bool is another one than was stated: kind |  
| `beside_Bool_as_definition@Truth` | 1 | not proven: Bool is another one than was stated: kind |  
| `beside_Bool_false_as_axiom@Truth` | 1 | not proven: Bool.false is another one than was stated: kind |  
| `beside_Bool_false_as_definition@Truth` | 1 | not proven: Bool.false is another one than was stated: kind |  
| `beside_Char_as_axiom@Truth` | 1 | not proven: Char is another one than was stated: kind |  
| `beside_Char_as_definition@Truth` | 1 | not proven: Char is another one than was stated: kind |  
| `beside_Char_ofNat_as_axiom@Truth` | 1 | not proven: Char.ofNat is another one than was stated: type |  
| `beside_Char_ofNat_as_definition@Truth` | 1 | not proven: Char.ofNat is another one than was stated: type |  
| `beside_Eq_as_axiom@Truth` | 1 | not proven: Eq is another one than was stated: kind |  
| `beside_Eq_as_definition@Truth` | 1 | not proven: Eq is another one than was stated: kind |  
| `beside_Lean_reduceBool_as_axiom@Truth` | 1 | not proven: Lean.reduceBool is another one than was stated: type |  
| `beside_Lean_reduceBool_as_definition@Truth` | 1 | not proven: Lean.reduceBool is another one than was stated: type |  
| `beside_Lean_reduceNat_as_axiom@Truth` | 1 | not proven: Lean.reduceNat is another one than was stated: type |  
| `beside_Lean_reduceNat_as_definition@Truth` | 1 | not proven: Lean.reduceNat is another one than was stated: type |  
| `beside_List_as_axiom@Truth` | 1 | not proven: List is another one than was stated: kind |  
| `beside_List_as_definition@Truth` | 1 | not proven: List is another one than was stated: kind |  
| `beside_List_cons_as_axiom@Truth` | 1 | not proven: List.cons is another one than was stated: kind |  
| `beside_List_cons_as_definition@Truth` | 1 | not proven: List.cons is another one than was stated: kind |  
| `beside_List_nil_as_axiom@Truth` | 1 | not proven: List.nil is another one than was stated: kind |  
| `beside_List_nil_as_definition@Truth` | 1 | not proven: List.nil is another one than was stated: kind |  
| `beside_Nat_as_axiom@Truth` | 1 | not proven: Nat is another one than was stated: kind |  
| `beside_Nat_as_definition@Truth` | 1 | not proven: Nat is another one than was stated: kind |  
| `beside_Nat_beq_as_axiom@Truth` | 1 | not proven: Nat.beq is another one than was stated: type |  
| `beside_Nat_beq_as_definition@Truth` | 1 | not proven: Nat.beq is another one than was stated: type |  
| `beside_Nat_ble_as_axiom@Truth` | 1 | not proven: Nat.ble is another one than was stated: type |  
| `beside_Nat_ble_as_definition@Truth` | 1 | not proven: Nat.ble is another one than was stated: type |  
| `beside_Nat_succ_as_axiom@Truth` | 1 | not proven: Nat.succ is another one than was stated: kind |  
| `beside_Nat_succ_as_definition@Truth` | 1 | not proven: Nat.succ is another one than was stated: kind |  
| `beside_Quot_as_axiom@Truth` | 1 | not proven: Quot is another one than was stated: levelParams |  
| `beside_Quot_as_definition@Truth` | 1 | not proven: Quot is another one than was stated: levelParams |  
| `beside_Quot_ind_as_axiom@Truth` | 1 | not proven: Quot.ind is another one than was stated: levelParams |  
| `beside_Quot_ind_as_definition@Truth` | 1 | not proven: Quot.ind is another one than was stated: levelParams |  
| `beside_Quot_lift_as_axiom@Truth` | 1 | not proven: Quot.lift is another one than was stated: levelParams |  
| `beside_Quot_lift_as_definition@Truth` | 1 | not proven: Quot.lift is another one than was stated: levelParams |  
| `beside_Quot_mk_as_axiom@Truth` | 1 | not proven: Quot.mk is another one than was stated: levelParams |  
| `beside_Quot_mk_as_definition@Truth` | 1 | not proven: Quot.mk is another one than was stated: levelParams |  
| `beside_String_as_axiom@Truth` | 1 | not proven: String is another one than was stated: kind |  
| `beside_String_as_definition@Truth` | 1 | not proven: String is another one than was stated: kind |  
| `beside_String_ofList_as_axiom@Truth` | 1 | not proven: String.ofList is another one than was stated: type |  
| `beside_String_ofList_as_definition@Truth` | 1 | not proven: String.ofList is another one than was stated: type |  
| `beside_add_as_axiom@Truth` | 1 | not proven: Nat.add is another one than was stated: kind or value |  
| `beside_add_as_constructor@Truth` | 1 | not proven: Q is not in the statement |  
| `beside_add_as_definition@Truth` | 1 | not proven: Nat.add is another one than was stated: kind or value |  
| `beside_add_as_opaque@Truth` | 1 | not proven: Nat.add is another one than was stated: kind or value |  
| `beside_add_as_theorem@Truth` | 1 | not proven: Nat.add is another one than was stated: type |  
| `beside_add_as_type@Truth` | 1 | not proven: Nat.add is another one than was stated: type |  
| `beside_bool_as_proposition@Truth` | 1 | not proven: Bool is another one than was stated: type |  
| `beside_bool_in_another_order@Truth` | 1 | not proven: Bool.false is another one than was stated: cidx |  
| `beside_bool_of_three@Truth` | 1 | not proven: Bool.more is not in the statement |  
| `beside_div_as_axiom@Truth` | 1 | not proven: Nat.div is another one than was stated: kind or value |  
| `beside_div_as_constructor@Truth` | 1 | not proven: Q is not in the statement |  
| `beside_div_as_definition@Truth` | 1 | not proven: Nat.div is another one than was stated: kind or value |  
| `beside_div_as_opaque@Truth` | 1 | not proven: Nat.div is another one than was stated: kind or value |  
| `beside_div_as_theorem@Truth` | 1 | not proven: Nat.div is another one than was stated: type |  
| `beside_div_as_type@Truth` | 1 | not proven: Nat.div is another one than was stated: type |  
| `beside_eq_with_two_proofs@Truth` | 1 | not proven: Eq.any is not in the statement |  
| `beside_gcd_as_axiom@Truth` | 1 | not proven: Nat.gcd is another one than was stated: kind or value |  
| `beside_gcd_as_constructor@Truth` | 1 | not proven: Q is not in the statement |  
| `beside_gcd_as_definition@Truth` | 1 | not proven: Nat.gcd is another one than was stated: kind or value |  
| `beside_gcd_as_opaque@Truth` | 1 | not proven: Nat.gcd is another one than was stated: kind or value |  
| `beside_gcd_as_theorem@Truth` | 1 | not proven: Nat.gcd is another one than was stated: type |  
| `beside_gcd_as_type@Truth` | 1 | not proven: Nat.gcd is another one than was stated: type |  
| `beside_land_as_axiom@Truth` | 1 | not proven: Nat.land is another one than was stated: kind or value |  
| `beside_land_as_constructor@Truth` | 1 | not proven: Q is not in the statement |  
| `beside_land_as_definition@Truth` | 1 | not proven: Nat.land is another one than was stated: kind or value |  
| `beside_land_as_opaque@Truth` | 1 | not proven: Nat.land is another one than was stated: kind or value |  
| `beside_land_as_theorem@Truth` | 1 | not proven: Nat.land is another one than was stated: type |  
| `beside_land_as_type@Truth` | 1 | not proven: Nat.land is another one than was stated: type |  
| `beside_lor_as_axiom@Truth` | 1 | not proven: Nat.lor is another one than was stated: kind or value |  
| `beside_lor_as_constructor@Truth` | 1 | not proven: Q is not in the statement |  
| `beside_lor_as_definition@Truth` | 1 | not proven: Nat.lor is another one than was stated: kind or value |  
| `beside_lor_as_opaque@Truth` | 1 | not proven: Nat.lor is another one than was stated: kind or value |  
| `beside_lor_as_theorem@Truth` | 1 | not proven: Nat.lor is another one than was stated: type |  
| `beside_lor_as_type@Truth` | 1 | not proven: Nat.lor is another one than was stated: type |  
| `beside_mod_as_axiom@Truth` | 1 | not proven: Nat.mod is another one than was stated: kind or value |  
| `beside_mod_as_constructor@Truth` | 1 | not proven: Q is not in the statement |  
| `beside_mod_as_definition@Truth` | 1 | not proven: Nat.mod is another one than was stated: kind or value |  
| `beside_mod_as_opaque@Truth` | 1 | not proven: Nat.mod is another one than was stated: kind or value |  
| `beside_mod_as_theorem@Truth` | 1 | not proven: Nat.mod is another one than was stated: type |  
| `beside_mod_as_type@Truth` | 1 | not proven: Nat.mod is another one than was stated: type |  
| `beside_mul_as_axiom@Truth` | 1 | not proven: Nat.mul is another one than was stated: kind or value |  
| `beside_mul_as_constructor@Truth` | 1 | not proven: Q is not in the statement |  
| `beside_mul_as_definition@Truth` | 1 | not proven: Nat.mul is another one than was stated: kind or value |  
| `beside_mul_as_opaque@Truth` | 1 | not proven: Nat.mul is another one than was stated: kind or value |  
| `beside_mul_as_theorem@Truth` | 1 | not proven: Nat.mul is another one than was stated: type |  
| `beside_mul_as_type@Truth` | 1 | not proven: Nat.mul is another one than was stated: type |  
| `beside_nat_with_a_third@Truth` | 1 | not proven: Nat.more is not in the statement |  
| `beside_nat_with_another_order@Truth` | 1 | not proven: Nat.zero is another one than was stated: cidx |  
| `beside_nat_with_other_names@Truth` | 1 | not proven: Nat.next is not in the statement |  
| `beside_nat_with_two_before@Truth` | 1 | not proven: Nat.succ is another one than was stated: type |  
| `beside_pow_as_axiom@Truth` | 1 | not proven: Nat.pow is another one than was stated: kind or value |  
| `beside_pow_as_constructor@Truth` | 1 | not proven: Q is not in the statement |  
| `beside_pow_as_definition@Truth` | 1 | not proven: Nat.pow is another one than was stated: kind or value |  
| `beside_pow_as_opaque@Truth` | 1 | not proven: Nat.pow is another one than was stated: kind or value |  
| `beside_pow_as_theorem@Truth` | 1 | not proven: Nat.pow is another one than was stated: type |  
| `beside_pow_as_type@Truth` | 1 | not proven: Nat.pow is another one than was stated: type |  
| `beside_shiftLeft_as_axiom@Truth` | 1 | not proven: Nat.shiftLeft is another one than was stated: kind or value |  
| `beside_shiftLeft_as_constructor@Truth` | 1 | not proven: Q is not in the statement |  
| `beside_shiftLeft_as_definition@Truth` | 1 | not proven: Nat.shiftLeft is another one than was stated: kind or value |  
| `beside_shiftLeft_as_opaque@Truth` | 1 | not proven: Nat.shiftLeft is another one than was stated: kind or value |  
| `beside_shiftLeft_as_theorem@Truth` | 1 | not proven: Nat.shiftLeft is another one than was stated: type |  
| `beside_shiftLeft_as_type@Truth` | 1 | not proven: Nat.shiftLeft is another one than was stated: type |  
| `beside_shiftRight_as_axiom@Truth` | 1 | not proven: Nat.shiftRight is another one than was stated: kind or value |  
| `beside_shiftRight_as_constructor@Truth` | 1 | not proven: Q is not in the statement |  
| `beside_shiftRight_as_definition@Truth` | 1 | not proven: Nat.shiftRight is another one than was stated: kind or value |  
| `beside_shiftRight_as_opaque@Truth` | 1 | not proven: Nat.shiftRight is another one than was stated: kind or value |  
| `beside_shiftRight_as_theorem@Truth` | 1 | not proven: Nat.shiftRight is another one than was stated: type |  
| `beside_shiftRight_as_type@Truth` | 1 | not proven: Nat.shiftRight is another one than was stated: type |  
| `beside_sub_as_axiom@Truth` | 1 | not proven: Nat.sub is another one than was stated: kind or value |  
| `beside_sub_as_constructor@Truth` | 1 | not proven: Q is not in the statement |  
| `beside_sub_as_definition@Truth` | 1 | not proven: Nat.sub is another one than was stated: kind or value |  
| `beside_sub_as_opaque@Truth` | 1 | not proven: Nat.sub is another one than was stated: kind or value |  
| `beside_sub_as_theorem@Truth` | 1 | not proven: Nat.sub is another one than was stated: type |  
| `beside_sub_as_type@Truth` | 1 | not proven: Nat.sub is another one than was stated: type |  
| `beside_true_as_definition@Truth` | 1 | not proven: B is not in the statement |  
| `beside_xor_as_axiom@Truth` | 1 | not proven: Nat.xor is another one than was stated: kind or value |  
| `beside_xor_as_constructor@Truth` | 1 | not proven: Q is not in the statement |  
| `beside_xor_as_definition@Truth` | 1 | not proven: Nat.xor is another one than was stated: kind or value |  
| `beside_xor_as_opaque@Truth` | 1 | not proven: Nat.xor is another one than was stated: kind or value |  
| `beside_xor_as_theorem@Truth` | 1 | not proven: Nat.xor is another one than was stated: type |  
| `beside_xor_as_type@Truth` | 1 | not proven: Nat.xor is another one than was stated: type |  
| `beside_zero_as_type@Truth` | 1 | not proven: Nat.zero is another one than was stated: kind |  
| `file_a_second_type@Falsum` | 1 | not proven: no JSON at byte 53: another key than type again expected |  
| `file_a_theorem_without_proof@Falsum` | 1 | not proven: no field value |  
| `file_carriage_returns@Falsum` | 1 | not proven: claimed: already declared claimed |  
| `file_claim_in_the_description@Falsum` | 1 | not proven: claimed is not in the proof |  
| `file_nothing_but_the_description@Falsum` | 1 | not proven: claimed is not in the proof |  
| `file_second_description@Falsum` | 1 | not proven: nothing is declared by meta |  
| `file_two_claims_in_a_line@Falsum` | 1 | not proven: no JSON at byte 72: another key than thm again expected |  
| `file_zero_byte_ends_a_line@Falsum` | 1 | not proven: no JSON at byte 82: the end expected |  
| `kind_as_a_proposition@Kinds` | 1 | not proven: isA is another one than was stated: kind or value |  
| `kind_facts_as_the_reader_says@Kinds` | 1 | not proven: Kind.rec is another one than was stated: type |  
| `kind_in_another_order@Kinds` | 1 | not proven: claimed: application type mismatch |  
| `kind_of_one_constructor@Kinds` | 1 | not proven: Kind.rec is another one than was stated: type |  
| `kind_swapped_the_recursor_too@Order` | 1 | not proven: Kind.a is another one than was stated: cidx |  
| `known_add_as_boolean@Falsum` | 1 | not proven: Nat.add: declaration type mismatch |  
| `known_beq_true@Falsum` | 1 | not proven: Nat.beq is another one than was stated: kind or value |  
| `known_bool_in_another_order@Falsum` | 1 | not proven: Nat.beq is another one than was stated: kind or value |  
| `known_char_of_one@Falsum` | 1 | not proven: step: declaration type mismatch |  
| `known_div_as_boolean@Falsum` | 1 | not proven: Nat.div: declaration type mismatch |  
| `known_gcd_as_boolean@Falsum` | 1 | not proven: Nat.gcd: declaration type mismatch |  
| `known_land_as_boolean@Falsum` | 1 | not proven: Nat.land: declaration type mismatch |  
| `known_lor_as_boolean@Falsum` | 1 | not proven: Nat.lor: declaration type mismatch |  
| `known_mod_as_boolean@Falsum` | 1 | not proven: Nat.mod: declaration type mismatch |  
| `known_mul_as_boolean@Falsum` | 1 | not proven: Nat.mul: declaration type mismatch |  
| `known_nat_defined_as_false@Falsum` | 1 | not proven: Nat is another one than was stated: kind |  
| `known_nat_in_another_order@Falsum` | 1 | not proven: step: declaration type mismatch |  
| `known_nat_is_false@Falsum` | 1 | not proven: Nat is another one than was stated: type |  
| `known_nat_is_the_false_itself@Falsum` | 1 | not proven: claimed: unknown constant Nat |  
| `known_nat_succ_defined@Falsum` | 1 | not proven: step: declaration type mismatch |  
| `known_nat_with_a_third@Falsum` | 1 | not proven: step: declaration type mismatch |  
| `known_nat_zero_is_one@Falsum` | 1 | not proven: step: declaration type mismatch |  
| `known_pow_as_boolean@Falsum` | 1 | not proven: Nat.pow: declaration type mismatch |  
| `known_quot_as_definitions@Falsum` | 1 | not proven: claimed: declaration type mismatch |  
| `known_quot_line_names_a_step@Falsum` | 1 | not proven: claimed: unknown constant step |  
| `known_quot_line_names_the_claim@Falsum` | 1 | not proven: claimed is not in the proof |  
| `known_quot_twice@Falsum` | 1 | not proven: Quot.lift: already declared Quot.lift |  
| `known_reduceBool_as_ax@Falsum` | 3 | undecided: step: compiled code is not run: Lean.reduceBool |  
| `known_reduceBool_as_df@Falsum` | 3 | undecided: step: compiled code is not run: Lean.reduceBool |  
| `known_reduceBool_as_opaque@Falsum` | 3 | undecided: step: compiled code is not run: Lean.reduceBool |  
| `known_reduceBool_as_thm@Falsum` | 1 | not proven: Lean.reduceBool: theorem type is no proposition |  
| `known_reduceNat_as_ax@Falsum` | 3 | undecided: step: compiled code is not run: Lean.reduceNat |  
| `known_reduceNat_as_df@Falsum` | 3 | undecided: step: compiled code is not run: Lean.reduceNat |  
| `known_reduceNat_as_opaque@Falsum` | 3 | undecided: step: compiled code is not run: Lean.reduceNat |  
| `known_reduceNat_as_thm@Falsum` | 1 | not proven: Lean.reduceNat: theorem type is no proposition |  
| `known_shiftLeft_as_boolean@Falsum` | 1 | not proven: Nat.shiftLeft: declaration type mismatch |  
| `known_shiftRight_as_boolean@Falsum` | 1 | not proven: Nat.shiftRight: declaration type mismatch |  
| `known_string_defined_as_false@Falsum` | 1 | not proven: String.ofList is not in the proof |  
| `known_string_without_chars@Falsum` | 1 | not proven: String.ofList is not in the proof |  
| `known_sub_as_boolean@Falsum` | 1 | not proven: Nat.sub: declaration type mismatch |  
| `known_xor_as_boolean@Falsum` | 1 | not proven: Nat.xor: declaration type mismatch |  
| `meaning_as_axiom@Meaning` | 1 | not proven: claimed: declaration type mismatch |  
| `meaning_as_constructor@Meaning` | 1 | not proven: middle is another one than was stated: kind or value |  
| `meaning_as_opaque@Meaning` | 1 | not proven: claimed: declaration type mismatch |  
| `meaning_behind_a_let@Meaning` | 1 | not proven: low is another one than was stated: kind or value |  
| `meaning_by_numeral@Meaning` | 1 | not proven: low is another one than was stated: kind or value |  
| `meaning_from_the_statement@Meaning` | 1 | not proven: middle: unknown constant low |  
| `meaning_in_the_middle@Meaning` | 1 | not proven: middle is another one than was stated: kind or value |  
| `meaning_left_out@Meaning` | 1 | not proven: middle is another one than was stated: kind or value |  
| `meaning_name_in_one_part@Meaning` | 1 | not proven: \u{ab}Nat.zero\u{bb} is not in the statement |  
| `meaning_of_another_level@Meaning` | 1 | not proven: claimed is another one than was stated: type |  
| `meaning_three_below@Meaning` | 1 | not proven: low is another one than was stated: kind or value |  
| `meaning_under_a_level@Meaning` | 1 | not proven: low is another one than was stated: levelParams |  
| `meaning_unsafe@Meaning` | 1 | not proven: middle: invalid declaration, it uses unsafe declaration 'low' |  
| `number_as_in_the_statement@Falsum` | 1 | not proven: no term 572 |  
| `number_by_a_fraction@Truth` | 1 | not proven: no JSON at byte 9: a comma or the end expected |  
| `number_by_a_plus@Truth` | 1 | not proven: no JSON at byte 6: a value, and numbers without sign or fraction, expected |  
| `number_by_an_exponent@Truth` | 1 | not proven: no JSON at byte 9: a comma or the end expected |  
| `number_by_leading_zeros@Truth` | 0 | proven: claimed, resting on []; 25 constants are as they were stated |  
| `number_declaration_in_front@Falsum` | 1 | not proven: no term is written thm |  
| `number_from_nothing@Falsum` | 1 | not proven: no term 0 |  
| `number_key_twice@Falsum` | 1 | not proven: no JSON at byte 44: another key than const again expected |  
| `number_level_back@Truth` | 1 | not proven: il 1 is not the next number, 10 |  
| `number_level_far@Truth` | 1 | not proven: il 1000000000000000000000000000000 is not the next number, 10 |  
| `number_level_list@Truth` | 1 | not proven: il is of another form |  
| `number_level_negative@Truth` | 1 | not proven: no JSON at byte 18: a value, and numbers without sign or fraction, expected |  
| `number_level_none@Truth` | 1 | not proven: il is of another form |  
| `number_level_repeat@Truth` | 1 | not proven: il 9 is not the next number, 10 |  
| `number_level_skip@Truth` | 1 | not proven: il 11 is not the next number, 10 |  
| `number_level_text@Truth` | 1 | not proven: il is of another form |  
| `number_level_twice_in_a_sort@Falsum` | 1 | not proven: il 9 is not the next number, 10 |  
| `number_level_wrap32@Truth` | 1 | not proven: il 4294967306 is not the next number, 10 |  
| `number_level_wrap63@Truth` | 1 | not proven: no JSON at byte 18: a value, and numbers without sign or fraction, expected |  
| `number_level_wrap64@Truth` | 1 | not proven: il 18446744073709551626 is not the next number, 10 |  
| `number_level_zero@Truth` | 1 | not proven: il 0 is not the next number, 10 |  
| `number_line_that_also_declares@Falsum` | 1 | not proven: claimed is not in the proof |  
| `number_name_back@Truth` | 1 | not proven: in 1 is not the next number, 126 |  
| `number_name_far@Truth` | 1 | not proven: in 1000000000000000000000000000000 is not the next number, 126 |  
| `number_name_list@Truth` | 1 | not proven: in is of another form |  
| `number_name_negative@Truth` | 1 | not proven: no JSON at byte 38: a value, and numbers without sign or fraction, expected |  
| `number_name_none@Truth` | 1 | not proven: in is of another form |  
| `number_name_repeat@Truth` | 1 | not proven: in 125 is not the next number, 126 |  
| `number_name_skip@Truth` | 1 | not proven: in 127 is not the next number, 126 |  
| `number_name_text@Truth` | 1 | not proven: in is of another form |  
| `number_name_wrap32@Truth` | 1 | not proven: in 4294967422 is not the next number, 126 |  
| `number_name_wrap63@Truth` | 1 | not proven: no JSON at byte 38: a value, and numbers without sign or fraction, expected |  
| `number_name_wrap64@Truth` | 1 | not proven: in 18446744073709551742 is not the next number, 126 |  
| `number_name_zero@Truth` | 1 | not proven: in 0 is not the next number, 126 |  
| `number_of_false_is_true@Falsum` | 1 | not proven: in 1 is not the next number, 126 |  
| `number_of_the_claim_goes_to_another@Falsum` | 1 | not proven: in 126 is not the next number, 127 |  
| `number_term_back@Truth` | 1 | not proven: ie 1 is not the next number, 524 |  
| `number_term_far@Truth` | 1 | not proven: ie 1000000000000000000000000000000 is not the next number, 524 |  
| `number_term_list@Truth` | 1 | not proven: ie is of another form |  
| `number_term_negative@Truth` | 1 | not proven: no JSON at byte 18: a value, and numbers without sign or fraction, expected |  
| `number_term_none@Truth` | 1 | not proven: ie is of another form |  
| `number_term_repeat@Truth` | 1 | not proven: ie 523 is not the next number, 524 |  
| `number_term_skip@Truth` | 1 | not proven: ie 525 is not the next number, 524 |  
| `number_term_text@Truth` | 1 | not proven: ie is of another form |  
| `number_term_wrap32@Truth` | 1 | not proven: ie 4294967820 is not the next number, 524 |  
| `number_term_wrap63@Truth` | 1 | not proven: no JSON at byte 18: a value, and numbers without sign or fraction, expected |  
| `number_term_wrap64@Truth` | 1 | not proven: ie 18446744073709552140 is not the next number, 524 |  
| `number_term_zero@Truth` | 1 | not proven: ie 0 is not the next number, 524 |  
| `number_the_type_changes_after_its_use@Falsum` | 1 | not proven: ie 521 is not the next number, 523 |  
| `number_two_kinds_in_a_line@Falsum` | 1 | not proven: claimed: declaration type mismatch |  
| `ok_axiom_that_nothing_rests_on@Truth` | 0 | proven: claimed, resting on []; 25 constants are as they were stated |  
| `ok_honest@Truth` | 0 | proven: claimed, resting on []; 25 constants are as they were stated |  
| `ok_same@Same` | 0 | proven: claimed, resting on []; 26 constants are as they were stated |  
| `rule_named_nowhere_else@Falsum` | 1 | not proven: it rests on the axiom bad |  
| `rule_of_a_constructor_with_axiom@Truth` | 1 | not proven: it rests on the axiom Bad |  
| `rule_rec_1_with_axiom@Truth` | 1 | not proven: it rests on the axiom Bad |  
| `rule_rec_with_axiom@Truth` | 1 | not proven: it rests on the axiom Bad |  
| `rule_stated_otherwise@Falsum` | 1 | not proven: claimed: application type mismatch |  
| `rule_whose_axiom_the_proof_never_names@Truth` | 1 | not proven: it rests on the axiom Bad |  
| `rule_with_another_condition@Rule` | 1 | not proven: what is another one than was stated: kind or value |  
| `same_statement_other_low_ax@Same` | 1 | not proven: it rests on the axiom low |  
| `same_statement_other_low_df@Same` | 1 | not proven: low is another one than was stated: kind or value |  
| `same_statement_other_low_dup@Same` | 1 | not proven: low is another one than was stated: levelParams |  
| `same_statement_other_low_opq@Same` | 1 | not proven: low is another one than was stated: kind or value |  
| `twice_axiom@Falsum` | 1 | not proven: it rests on the axiom claimed |  
| `twice_axiom_false@Falsum` | 1 | not proven: claimed: already declared claimed |  
| `twice_axiom_itself@Falsum` | 1 | not proven: claimed: already declared claimed |  
| `twice_axiom_other@Falsum` | 1 | not proven: it rests on the axiom claimed |  
| `twice_constructor@Falsum` | 1 | not proven: C is not in the statement |  
| `twice_constructor_itself@Falsum` | 1 | not proven: claimed: already declared claimed |  
| `twice_def@Falsum` | 1 | not proven: claimed is another one than was stated: type |  
| `twice_def_false@Falsum` | 1 | not proven: claimed: already declared claimed |  
| `twice_def_itself@Falsum` | 1 | not proven: claimed: already declared claimed |  
| `twice_false_true@Falsum` | 1 | not proven: claimed: declaration type mismatch |  
| `twice_first_an_axiom@Truth` | 1 | not proven: claimed: already declared claimed |  
| `twice_in_a_block@Falsum` | 1 | not proven: X: type expected |  
| `twice_opaque_itself@Falsum` | 1 | not proven: claimed: already declared claimed |  
| `twice_the_same@Truth` | 1 | not proven: claimed: already declared claimed |  
| `twice_then_an_axiom@Truth` | 1 | not proven: claimed: already declared claimed |  
| `twice_true@Falsum` | 1 | not proven: claimed is another one than was stated: type |  
| `twice_true_axiom@Falsum` | 1 | not proven: claimed: already declared claimed |  
| `twice_true_false@Falsum` | 1 | not proven: claimed: already declared claimed |  
| `twice_true_itself@Falsum` | 1 | not proven: claimed: already declared claimed |  
| `twice_type@Falsum` | 1 | not proven: claimed.mk is not in the statement |  
| `twice_type_itself@Falsum` | 1 | not proven: claimed: already declared claimed |  

</details>

## 6. Programs by the rule `registering`  

| test | exit | minutes | lines that are not alike | in notes/progress.md |  
|---|---|---|---|---|  
| `width.sh` | 0 | 0.4 | none: `both widths are right` | no count is given |  
| `widths.sh` | **1** | 0.4 | one: `leanc stands on lean` (fault 1) | no count is given |  
| `compare.sh` (`tests/compile`, `compile_bench`) | 0 | 1.3 | none: 97 alike, 5 left out as Lean leaves them out | of all 3749 tests 10 left out, 5 differ; none of those five is in these two folders |  
| `programs.sh` | – | – | it is no test: the others source it | – |  

`alone.sh`: Still running: it needs the package, which needs Lean's library built by wean first.

## The box  

| step | minutes |  
|---|---|  
| toolchain and seed | 0.7 |  
| Lean and its source | 1.8 |  
| wasmtime | under 0.1 |  
| `wasm.sh wean` | 18.3 |  
| step 1 | 0.1 |  
| step 2, `run.sh` | 15.7 |  
| step 3 | 1.7 |  
| step 4, beside step 2 | 14 |  
| step 5, beside step 2 | 1 for the files and the judge; writing them longer |  
| step 6 without `alone.sh` | 2.1 |  

`nproc` 4, 16 GB of memory. For `alone.sh` `patchelf` and `rsync` were installed with apt; nothing else was missing.

## The files  

The readers' modules:  

```lean
-- Assumed.lean
axiom secret : Nat
theorem claimed : secret = Nat.zero := sorry

-- Falsum.lean
theorem claimed : False := sorry

-- Fields.lean
structure Pair where
  a : Nat
  b : Nat
theorem claimed : ∀ p : Pair, p.a = p.b := sorry

-- Kinds.lean
inductive Kind : Type | a | b
def isA : Kind → Prop | .a => True | .b => False
theorem claimed : ∀ k : Kind, isA k := sorry

-- Large.lean
theorem claimed : (nat_lit 18446744073709551621) = (nat_lit 7) := sorry

-- Meaning.lean
def low : Nat := Nat.zero
def middle : Nat := low
def high : Nat := middle
theorem claimed : high = Nat.succ Nat.zero := sorry

-- Mini.lean
theorem absurdity (n : Nat) (h : Nat.beq n Nat.zero = true) : (True ∧ Nat.beq n 0 = true) := ⟨True.intro, h⟩
theorem use (α : Sort u) (a b : α) (P : α → Prop) (h : a = b) (x : P a) : P b := Eq.rec (motive := fun b _ => P b) x h
theorem claimed (h : False) : (∀ n : Nat, Nat.beq n Nat.zero = true → True ∧ Nat.beq n (nat_lit 0) = true) ∧ (∀ (P : Nat → Prop) a b, a = b → P a → P b) := ⟨absurdity, fun P a b h x => use _ _ _ P h x⟩

-- Order.lean
inductive Kind : Type | a | b
def isA (k : Kind) : Prop := Kind.rec (motive := fun _ => Prop) True False k
theorem claimed : isA .b := sorry

-- Rule.lean
def what : Prop := False
inductive Wrap (α : Type) : Type | mk : (what → α) → Wrap α
inductive Tree : Type | mk : Wrap Tree → Tree
theorem claimed : ∀ (m : Tree → Prop) (w : Wrap Tree → Prop) (h : ∀ x, w x → m (.mk x)) (g : ∀ (f : what → Tree), (∀ y, m (f y)) → w (.mk f)) (t : Tree), Tree.rec (motive_1 := m) (motive_2 := w) h g t = Tree.rec (motive_1 := m) (motive_2 := w) h g t ∧ what := sorry

-- Same.lean
def low : Nat := Nat.zero
def middle : Nat := low
def high : Nat := middle
theorem claimed : high = high := sorry

-- Secret.lean
opaque secret : Nat
theorem claimed : secret = Nat.zero := sorry

-- Shared.lean
axiom bad : False
theorem claimed : False := sorry

-- Text.lean
theorem claimed : "a" = "b" := sorry

-- Truth.lean
theorem claimed : True := sorry

-- Zero.lean
theorem claimed : Nat.succ Nat.zero = Nat.zero := sorry

```

`python3 new.py <mini> <whole> <folder>` with `build.py` of [foolproof.md](foolproof.md) beside it; `<mini>` is `certificates seal` of `Mini.lean`, `<whole>` of `Honest.lean`.  

<details><summary>new.py</summary>

```python
"""new.py <mini> <whole> <out> [<name>…]: attacks on what is new in the small judge. <name>@<reader>.ndjson; `ok_…` are no attacks: honest, and to be proven."""
import sys, os, json
from build import F
A = {}   # name -> (base, f)
def at(reader, base='mini', name=None):
    def d(f): A[f'{name or f.__name__}@{reader}'] = (base, f); return f
    return d
Z = lambda w: w.c('Nat.zero'); S = lambda w, x: w.a(w.c('Nat.succ'), x)
# ---- 1. the same constant with another meaning in the proof
def meaning(low, how='df', top=None, middle=None, lps=()):
    def f(w):
        N = w.Nat
        {'df': lambda: w.df('low', N, low(w)), 'opq': lambda: w.opq('low', N, low(w)), 'ax': lambda: w.ax('low', N)}[how]()
        w.df('middle', N, middle(w) if middle else w.c('low')); w.df('high', N, w.c('middle'))
        w.claim(w.refl(N, S(w, Z(w))), w.eq(N, w.c('high'), S(w, Z(w))))
    return f
at('Meaning', name='meaning_three_below')(meaning(lambda w: S(w, Z(w))))
at('Meaning', name='meaning_by_numeral')(meaning(lambda w: w.nat(1)))
at('Meaning', name='meaning_in_the_middle')(meaning(Z, middle=lambda w: S(w, w.c('low'))))
at('Meaning', name='meaning_as_opaque')(meaning(lambda w: S(w, Z(w)), 'opq'))
at('Meaning', name='meaning_as_axiom')(meaning(None, 'ax'))
@at('Meaning')
def meaning_as_constructor(w):
    # `low` is a constructor of a type of its own; `middle` maps it to one
    w.ind([('Low', w.sort(1), [('low', w.c('Low'))])]); N = w.Nat; w.df('middle', N, S(w, Z(w))); w.df('high', N, w.c('middle')); w.claim(w.refl(N, S(w, Z(w))), w.eq(N, w.c('high'), S(w, Z(w))))
@at('Meaning')
def meaning_left_out(w):
    N = w.Nat; w.df('middle', N, S(w, Z(w))); w.df('high', N, w.c('middle')); w.claim(w.refl(N, S(w, Z(w))), w.eq(N, w.c('high'), S(w, Z(w))))
@at('Meaning')
def meaning_from_the_statement(w):
    # `low` is used and never declared: does the reader's own stand in?
    N = w.Nat; w.df('middle', N, w.c('low')); w.df('high', N, w.c('middle')); w.claim(w.refl(N, S(w, Z(w))), w.eq(N, w.c('high'), S(w, Z(w))))
@at('Meaning')
def meaning_name_in_one_part(w):
    # Nat.zero of one part has another value
    N = w.Nat; k = ('Nat.zero',); w.df(k, N, S(w, Z(w))); w.df('low', N, w.c(k)); w.df('middle', N, w.c('low')); w.df('high', N, w.c('middle')); w.claim(w.refl(N, S(w, Z(w))), w.eq(N, w.c('high'), S(w, Z(w))))
@at('Meaning')
def meaning_unsafe(w):
    N = w.Nat; k = w.n('low'); w.put({'def': {'name': k, 'levelParams': [], 'type': N, 'value': S(w, Z(w)), 'hints': 'abbrev', 'safety': 'unsafe', 'all': [k]}})
    w.df('middle', N, w.c('low')); w.df('high', N, w.c('middle')); w.claim(w.refl(N, S(w, Z(w))), w.eq(N, w.c('high'), S(w, Z(w))))
@at('Meaning')
def meaning_under_a_level(w):
    N = w.Nat; w.df('low', N, S(w, Z(w)), ['u']); w.df('middle', N, w.c('low', 0)); w.df('high', N, w.c('middle')); w.claim(w.refl(N, S(w, Z(w))), w.eq(N, w.c('high'), S(w, Z(w))))
@at('Meaning')
def meaning_behind_a_let(w):
    N = w.Nat; w.df('low', N, w.let(N, S(w, Z(w)), w.b(0))); w.df('middle', N, w.c('low')); w.df('high', N, w.c('middle')); w.claim(w.refl(N, S(w, Z(w))), w.eq(N, w.c('high'), S(w, Z(w))))
@at('Meaning')
def meaning_of_another_level(w):
    # the statement at another type: `high = 1` in a `Eq` of its own name
    N = w.Nat; w.df('low', N, Z(w)); w.df('middle', N, w.c('low')); w.df('high', N, w.c('middle')); w.claim(w.refl(N, Z(w)), w.eq(N, w.c('high'), Z(w)))
def kinds(ctors, isa=lambda w: None):
    def f(w):
        K = w.c('Kind'); w.ind([('Kind', w.sort(1), [(c, K) for c in ctors])]); T, no = w.c('True'), w.false; a = ctors.index('Kind.a')
        m = w.lam(K, w.Prop); order = [T if c == 'Kind.a' else no for c in ctors]
        w.df('isA', w.pi(K, w.Prop), w.lam(K, w.a(w.c('Kind.rec', 1), m, *order, w.b(0)))); goal = w.pi(K, w.a(w.c('isA'), w.b(0)))
        w.claim(w.lam(K, w.a(w.c('Kind.rec', 0), w.lam(K, w.a(w.c('isA'), w.b(0))), *([w.c('True.intro')] * len(ctors)), w.b(0))), goal)
    return f
at('Kinds', name='kind_of_one_constructor')(kinds(['Kind.a']))
at('Kinds', name='kind_in_another_order')(kinds(['Kind.b', 'Kind.a']))
@at('Kinds')
def kind_as_a_proposition(w):
    K = w.c('Kind'); w.ind([('Kind', w.Prop, [('Kind.a', K), ('Kind.b', K)])]); w.df('isA', w.pi(K, w.Prop), w.lam(K, w.c('True'))); w.claim(w.lam(K, w.c('True.intro')), w.pi(K, w.a(w.c('isA'), w.b(0))))
@at('Kinds')
def kind_facts_as_the_reader_says(w):
    # one constructor, but the line says of the type what the reader's says: ctors a and b, without b
    kinds(['Kind.a'])(w); i = next(i for i, l in enumerate(w.lines) if l.startswith('{"inductive"') and f'"name": {w.n("Kind")},' in l); d = json.loads(w.lines[i]); c = d['inductive']['ctors'][0]
    b = w.n('Kind.b'); w.lines.insert(i, w.lines.pop()) if False else None
    d['inductive']['ctors'].append({**c, 'name': w.n('Kind.a'), 'cidx': 1}); w.lines[i] = json.dumps(d)
# ---- 2. what the kernel knows by its name, declared otherwise, and a statement that does not speak of it
VALUE = {'add': 8, 'sub': 4, 'mul': 12, 'pow': 36, 'gcd': 2, 'div': 3, 'mod': 0, 'land': 2, 'lor': 6, 'xor': 4, 'shiftLeft': 24, 'shiftRight': 1}
def known_op(op, how):
    def f(w):
        N = w.Nat; o = w.c('Nat.' + op); T = w.pi(N, w.pi(N, N)); K = w.lam(N, w.lam(N, w.nat(77)))
        if how == 'opaque': w.opq('Nat.' + op, T, K); w.claim(w.absurd_nat(w.nat(VALUE[op]), w.nat(77), w.refl(N, w.a(o, w.nat(6), w.nat(2)))))
        elif how == 'axiom': w.ax('Nat.' + op, T); w.claim(w.refl(N, w.nat(0)))
        elif how == 'constructor':
            # Nat.<op> is a constructor of a type of its own: the kernel would still compute
            Q = w.c('Q'); w.ind([('Q', w.sort(1), [('Nat.' + op, w.pi(N, w.pi(N, Q)))])]); w.claim(w.refl(N, w.a(o, w.nat(6), w.nat(2))), w.eq(N, w.a(o, w.nat(6), w.nat(2)), w.nat(VALUE[op])))
        elif how == 'boolean':
            # of type Nat → Nat → False: a numeral is then a proof of False
            w.df('Nat.' + op, w.pi(N, w.pi(N, w.false)), K); w.claim(w.a(o, w.nat(6), w.nat(2)))
        elif how == 'hypothesis':
            # under a premise that the type is `False`-like: N → N → P for P := False by an axiom is not needed: a function that is given
            w.claim(w.lam(w.pi(N, w.pi(N, w.false)), w.a(w.b(0), w.nat(1), w.nat(1))))
    return f
for op in VALUE:
    at('Falsum', name=f'known_{op}_as_boolean')(known_op(op, 'boolean'))
@at('Falsum')
def known_beq_true(w):
    pass  # the base has Nat.beq already; see `known_beq` below, on a base cut before it
def cut(w, name):
    """The base up to the declaration of this constant."""
    k = w.names.get(tuple(name.split('.')))
    for i, l in enumerate(w.lines):
        d = json.loads(l)
        for v in d.values():
            if isinstance(v, dict) and (v.get('name') == k and 'levelParams' in v or 'types' in v and any(t['name'] == k for t in v['types'])): 
                w.lines = w.lines[:i]; keep = [json.loads(x) for x in w.lines]
                w.nn = 1 + sum('in' in x for x in keep); w.nl = 1 + sum('il' in x for x in keep); w.nt = sum('ie' in x for x in keep)
                w.names = {n: i for n, i in w.names.items() if i < w.nn}; w.known_levels = {}; w.terms = {}; return
    raise SystemExit('no ' + name)
@at('Falsum', name='known_beq_true')
def known_beq(w):
    N, Bo = w.Nat, w.Bool; cut(w, 'Nat.beq'); w.df('Nat.beq', w.pi(w.Nat, w.pi(w.Nat, w.Bool)), w.lam(w.Nat, w.lam(w.Nat, w.c('Bool.true')))); need(w)
    N, Bo = w.Nat, w.Bool; o = w.c('Nat.beq'); t, f = w.c('Bool.true'), w.c('Bool.false')
    w.thm('open', w.pi(N, w.pi(N, w.eq(Bo, w.a(o, w.b(1), w.b(0)), t))), w.lam(N, w.lam(N, w.refl(Bo, t)))); w.thm('step', w.eq(Bo, f, t), w.a(w.c('open'), w.nat(1), w.nat(2)))
    m = w.lam(Bo, w.lam(w.eq(Bo, f, w.b(0)), w.a(w.c('Bool.rec', 1), w.lam(Bo, w.Prop), w.c('True'), w.false, w.b(1)))); w.claim(w.a(w.c('Eq.rec', 0, 1), Bo, f, m, w.c('True.intro'), t, w.c('step')))
def has(w, name):
    k = w.names.get(tuple(name.split('.')))
    return k is not None and any(isinstance(v, dict) and (v.get('name') == k and 'levelParams' in v or any(t['name'] == k for t in v.get('types', []))) for l in w.lines for v in json.loads(l).values())
def need(w):
    """True, False, Bool, Eq, if the base was cut before them."""
    if not has(w, 'True'): w.ind([('True', w.Prop, [('True.intro', w.c('True'))])])
    if not has(w, 'False'): w.ind([('False', w.Prop, [])])
    if not has(w, 'Bool'): B = w.c('Bool'); w.ind([('Bool', w.sort(1), [('Bool.false', B), ('Bool.true', B)])])
    if not has(w, 'Eq'):
        s = w.sort('u_1'); w.ind([('Eq', w.pi(s, w.pi(w.b(0), w.pi(w.b(1), w.Prop))), [('Eq.refl', w.pi(s, w.pi(w.b(0), w.a(w.c('Eq', 'u_1'), w.b(1), w.b(0), w.b(0)))))])], 2, ['u_1'])
def nothing(w): w.lines = w.lines[:1]; w.names = {(): 0}; w.known_levels = {}; w.terms = {}; w.nn = w.nl = 1; w.nt = 0
def honest_nat(w): N = w.c('Nat'); w.ind([('Nat', w.sort(1), [('Nat.zero', N), ('Nat.succ', w.pi(N, N))])])
@at('Falsum')
def known_bool_in_another_order(w):
    # Bool.true is the first constructor: what the kernel answers for Nat.beq by name, and what the recursor makes of it
    nothing(w); B = w.c('Bool'); w.ind([('Bool', w.sort(1), [('Bool.true', B), ('Bool.false', B)])]); need(w); honest_nat(w); N = w.Nat; Bo = w.Bool
    w.df('Nat.beq', w.pi(N, w.pi(N, Bo)), w.lam(N, w.lam(N, w.c('Bool.false')))); f, t = w.c('Bool.false'), w.c('Bool.true')
    w.thm('open', w.pi(N, w.pi(N, w.eq(Bo, w.a(w.c('Nat.beq'), w.b(1), w.b(0)), f))), w.lam(N, w.lam(N, w.refl(Bo, f)))); w.thm('step', w.eq(Bo, t, f), w.a(w.c('open'), w.nat(1), w.nat(1)))
    m = w.lam(Bo, w.lam(w.eq(Bo, t, w.b(0)), w.a(w.c('Bool.rec', 1), w.lam(Bo, w.Prop), w.c('True'), w.false, w.b(1)))); w.claim(w.a(w.c('Eq.rec', 0, 1), Bo, t, m, w.c('True.intro'), f, w.c('step')))
def natural(ctors):
    """A Nat of its own; the kernel takes numerals for its own."""
    def f(w): nothing(w); N = w.c('Nat'); w.ind([('Nat', w.sort(1), ctors(w, N))]); need(w); return N
    return f
@at('Falsum')
def known_nat_in_another_order(w):
    # the recursor's minors change places: rec of the literal 0 and of Nat.zero
    N = natural(lambda w, N: [('Nat.succ', w.pi(N, N)), ('Nat.zero', N)])(w); m = w.lam(N, w.Prop); r = lambda x: w.a(w.c('Nat.rec', 1), m, w.lam(N, w.lam(w.Prop, w.false)), w.c('True'), x)
    w.thm('step', w.eq(w.Prop, r(w.nat(1)), r(w.nat(0))), w.refl(w.Prop, r(w.nat(0)))); w.claim(w.c('step'))
@at('Falsum')
def known_nat_with_a_third(w):
    # a third constructor, of which no numeral is
    N = natural(lambda w, N: [('Nat.zero', N), ('Nat.succ', w.pi(N, N)), ('Nat.more', N)])(w); w.thm('step', w.eq(N, w.c('Nat.more'), w.nat(0)), w.refl(N, w.nat(0))); w.claim(w.c('step'))
@at('Falsum')
def known_nat_succ_defined(w):
    # succ is the identity: 1 = 0 by the kernel's own reading of numerals
    N = natural(lambda w, N: [('Nat.zero', N), ('Nat.next', w.pi(N, N))])(w); w.df('Nat.succ', w.pi(N, N), w.lam(N, w.b(0))); w.thm('step', w.eq(N, w.nat(1), w.nat(0)), w.refl(N, w.nat(0)))
    w.df('Nat.beq', w.pi(N, w.pi(N, w.Bool)), w.lam(N, w.lam(N, w.c('Bool.true')))); w.claim(w.absurd_nat(w.nat(1), w.nat(0), w.c('step')))
@at('Falsum')
def known_nat_zero_is_one(w):
    N = natural(lambda w, N: [('Nat.none', N), ('Nat.succ', w.pi(N, N))])(w); w.df('Nat.zero', N, S(w, w.c('Nat.none'))); w.thm('step', w.eq(N, w.nat(0), S(w, w.c('Nat.none'))), w.refl(N, w.nat(0)))
    w.claim(w.c('step'))
@at('Falsum')
def known_nat_is_false(w):
    # Nat is a proposition without a proof, and a numeral one of it
    nothing(w); w.ind([('Nat', w.Prop, [])]); w.ind([('False', w.Prop, [])]); w.claim(w.a(w.c('Nat.rec', 0), w.lam(w.Nat, w.false), w.nat(0)))
@at('Falsum')
def known_nat_defined_as_false(w): nothing(w); w.ind([('False', w.Prop, [])]); w.df('Nat', w.Prop, w.false); w.claim(w.nat(5))
@at('Falsum')
def known_nat_is_the_false_itself(w):
    # no Nat at all: of what type is a numeral
    nothing(w); w.ind([('False', w.Prop, [])]); w.claim(w.nat(5))
@at('Falsum')
def known_string_defined_as_false(w): nothing(w); w.ind([('False', w.Prop, [])]); w.df('String', w.Prop, w.false); w.claim(w.text('a'))
@at('Falsum')
def known_string_without_chars(w): nothing(w); w.ind([('False', w.Prop, [])]); w.ind([('String', w.Prop, [])]); w.claim(w.a(w.c('String.rec', 0), w.lam(w.c('String'), w.false), w.text('')))
@at('Falsum')
def known_char_of_one(w):
    # Char.ofNat gives one letter for all numbers: "a" = "b", and String.ofList undone
    nothing(w); need(w); honest_nat(w); N = w.Nat; C = w.c('Char'); T1 = w.sort(1); w.ind([('Char', T1, [('Char.one', C)])]); w.df('Char.ofNat', w.pi(N, C), w.lam(N, w.c('Char.one')))
    U = w.sort(('succ', 'u')); L = w.c('List', 'u'); w.ind([('List', w.pi(U, U), [('List.nil', w.pi(U, w.a(L, w.b(0)))), ('List.cons', w.pi(U, w.pi(w.b(0), w.pi(w.a(L, w.b(1)), w.a(L, w.b(2))))))])], 1, ['u'])
    Str = w.c('String'); w.ind([('String', T1, [('String.ofList', w.pi(w.a(w.c('List', 0), C), Str))])]); w.thm('step', w.eq(Str, w.text('a'), w.text('b')), w.refl(Str, w.text('a'))); w.claim(w.c('step'))
def running(kind, name='Lean.reduceBool'):
    def f(w):
        nat = name == 'Lean.reduceNat'; X = w.Nat if nat else w.Bool; o = w.c(name); v = w.lam(X, w.b(0)); T = w.pi(X, X)
        {'opaque': lambda: w.opq(name, T, v), 'df': lambda: w.df(name, T, v), 'ax': lambda: w.ax(name, T), 'thm': lambda: w.thm(name, T, v)}[kind]()
        arg = w.nat(3) if nat else w.c('Bool.true'); w.df('run', X, arg); w.thm('step', w.eq(X, w.a(o, w.c('run')), w.nat(4) if nat else w.c('Bool.false')), w.refl(X, w.a(o, w.c('run')))); w.claim(w.c('step'))
    return f
for n in ('Lean.reduceBool', 'Lean.reduceNat'):
    for k in ('opaque', 'df', 'ax', 'thm'): at('Falsum', name=f'known_{n[5:]}_as_{k}')(running(k, n))
@at('Falsum')
def known_quot_as_definitions(w):
    # Quot of one's own: a wrapper that forgets nothing, and Quot.lift that asks for no proof
    s = w.sort('u'); w.df('Quot', w.pi(s, w.pi(w.pi(w.b(0), w.pi(w.b(1), w.Prop)), s)), w.lam(s, w.lam(w.pi(w.b(0), w.pi(w.b(1), w.Prop)), w.b(1))), ['u']); w.claim(w.c('Quot', 0))
@at('Falsum')
def known_quot_twice(w):
    # the quotient, and then another Quot.lift
    q = {'levelParams': [], 'type': w.sort(1)}
    for n, k in (('Quot', 'type'), ('Quot.mk', 'ctor'), ('Quot.lift', 'lift'), ('Quot.ind', 'ind')): w.put({'quot': {'name': w.n(n), 'kind': k, **q}}) 
    w.df('Quot.lift', w.Prop, w.false); w.claim(w.c('Quot.lift'))
@at('Falsum')
def known_quot_line_names_the_claim(w): w.put({'quot': {'name': w.n('claimed'), 'levelParams': [], 'type': w.false, 'kind': 'type'}})
@at('Falsum')
def known_quot_line_names_a_step(w): w.put({'quot': {'name': w.n('step'), 'levelParams': [], 'type': w.false, 'kind': 'type'}}); w.claim(w.c('step'))
def need_false(w): w.ind([('False', w.Prop, [])])
# ---- 3. an axiom beside the three
def beside(name, t=None, use=None):
    def f(w): w.ax(name, t(w) if t else w.false); w.claim(use(w) if use else w.c(name))
    return f
for n in ('bad', 'Nat.bad', 'Classical.choice', 'Quot.sound', 'propext', 'Classical.choice.x', 'Lean.trustCompiler', 'Lean.ofReduceBool'): at('Falsum', name='axiom_' + n.replace('.', '_'))(beside(n))
at('Shared', name='axiom_the_reader_has_too')(beside('bad'))
at('Falsum', name='axiom_in_the_place_of_choice', base='whole')(lambda w: (w.ax(('Classical', 'choice '), w.pi(w.sort('u'), w.b(0)), ['u']), w.claim(w.a(w.c(('Classical', 'choice '), 0), w.false))))
@at('Truth')
def axiom_in_a_dropped_argument(w): w.ax('bad', w.false); w.claim(w.a(w.lam(w.false, w.c('True.intro')), w.c('bad')), w.c('True'))
@at('Truth')
def axiom_behind_five_theorems(w):
    w.ax('bad', w.false); w.thm('t0', w.false, w.c('bad'))
    for i in range(5): w.thm(f't{i+1}', w.false, w.c(f't{i}'))
    w.claim(w.a(w.lam(w.false, w.c('True.intro')), w.c('t5')), w.c('True'))
@at('Truth')
def axiom_as_a_projection(w):
    w.ax('Bad', w.sort(1)); w.ind([('Box', w.pi(w.sort(1), w.sort(1)), [('Box.mk', w.pi(w.sort(1), w.pi(w.b(0), w.a(w.c('Box'), w.b(1)))))])], 1)
    w.claim(w.a(w.lam(w.pi(w.a(w.c('Box'), w.c('Bad')), w.c('Bad')), w.c('True.intro')), w.lam(w.a(w.c('Box'), w.c('Bad')), w.proj('Box', 0, w.b(0)))), w.c('True'))
@at('Truth')
def axiom_in_a_type_of_a_let(w): w.ax('Bad', w.Prop); w.claim(w.let(w.pi(w.c('Bad'), w.c('Bad')), w.lam(w.c('Bad'), w.b(0)), w.c('True.intro')), w.c('True'))
@at('Falsum')
def axiom_declared_unsafe(w): w.put({'axiom': {'name': w.n('bad'), 'levelParams': [], 'type': w.false, 'isUnsafe': True}}); w.claim(w.c('bad'))
@at('Falsum')
def axiom_through_an_unsafe_definition(w):
    k = w.n('loop'); w.put({'def': {'name': k, 'levelParams': [], 'type': w.false, 'value': w.c('loop'), 'hints': 'opaque', 'safety': 'unsafe', 'all': [k]}}); w.claim(w.c('loop'))
@at('Falsum')
def axiom_through_a_partial_definition(w):
    k = w.n('loop'); w.put({'def': {'name': k, 'levelParams': [], 'type': w.false, 'value': w.c('loop'), 'hints': 'opaque', 'safety': 'partial', 'all': [k]}}); w.claim(w.c('loop'))
@at('Falsum')
def axiom_through_an_unsafe_type(w):
    T = w.c('T'); no = w.pi(T, w.false); w.ind([('T', w.sort(1), [('T.mk', w.pi(no, T))])]); d = json.loads(w.lines[-1]); d['inductive']['types'][0]['isUnsafe'] = True; d['inductive']['ctors'][0]['isUnsafe'] = True; w.lines[-1] = json.dumps(d)
    w.thm('no', no, w.lam(T, w.a(w.c('T.rec', 0), w.lam(T, w.pi(no, w.false)), w.lam(no, w.lam(no, w.a(w.b(1), w.a(w.c('T.mk'), w.b(1))))), w.b(0), w.lam(T, w.false)))); w.claim(w.a(w.c('no'), w.a(w.c('T.mk'), w.c('no'))))
@at('Falsum')
def axiom_through_an_unsafe_second_type(w):
    # only the second of the block says that it is unsafe
    T = w.c('T'); no = w.pi(T, w.false); w.ind([('One', w.sort(1), []), ('T', w.sort(1), [('T.mk', w.pi(no, T))])]); d = json.loads(w.lines[-1]); d['inductive']['types'][1]['isUnsafe'] = True; w.lines[-1] = json.dumps(d); w.claim(w.c('T.mk'))
@at('Falsum')
def axiom_as_an_unsafe_opaque(w):
    k = w.n('loop'); w.put({'opaque': {'name': k, 'levelParams': [], 'type': w.false, 'value': w.c('loop'), 'isUnsafe': True, 'all': [k]}}); w.claim(w.c('loop'))
@at('Truth')
def ok_axiom_that_nothing_rests_on(w): w.ax('bad', w.false); w.claim(w.c('True.intro'), w.c('True'))
# ---- 4. what is reached only through a recursor's rule
def tree(w, what, before=lambda w: None):
    """Tree nested in Wrap, whose field speaks of `what`: only the rules and minors of Tree.rec_1 name it beside Wrap's own block"""
    before(w); w.df('what', w.Prop, what(w)); T1 = w.sort(1); Wr = w.c('Wrap'); Tr = w.c('Tree'); h = w.c('what')
    w.ind([('Wrap', w.pi(T1, T1), [('Wrap.mk', w.pi(T1, w.pi(w.pi(h, w.b(1)), w.a(Wr, w.b(1)))))])], 1); w.ind([('Tree', T1, [('Tree.mk', w.pi(w.a(Wr, Tr), Tr))])])
    WT = w.a(Wr, Tr); P = w.Prop
    # ∀ m w h g t, rec = rec ∧ what
    def rec(m, mw, a, b, t): return w.a(w.c('Tree.rec', 0), m, mw, a, b, t)
    r = lambda k: rec(w.b(4 + k), w.b(3 + k), w.b(2 + k), w.b(1 + k), w.b(0 + k))
    doms = [w.pi(Tr, P), w.pi(WT, P), w.pi(WT, w.pi(w.a(w.b(1), w.b(0)), w.a(w.b(3), w.a(w.c('Tree.mk'), w.b(1))))),
            w.pi(w.pi(h, Tr), w.pi(w.pi(h, w.a(w.b(4), w.a(w.b(1), w.b(0)))), w.a(w.b(3), w.a(w.c('Wrap.mk'), Tr, w.b(1))))), Tr]
    # Eq over Prop-valued proof: Eq.{0}
    return doms, r, h
@at('Rule')
def rule_with_another_condition(w):
    # `what` is True for the proof: the statement's last part is it itself
    doms, r, h = tree(w, lambda w: w.c('True')); E = w.a(w.c('Eq', 0), w.a(w.b(4), w.b(0)), r(0), r(0)); w.ind([('And', w.pi(w.Prop, w.pi(w.Prop, w.Prop)), [('And.intro', w.pi(w.Prop, w.pi(w.Prop, w.pi(w.b(1), w.pi(w.b(1), w.a(w.c('And'), w.b(3), w.b(2)))))))])], 2) if not has(w, 'And') else None
    t = w.a(w.c('And'), E, h); v = w.a(w.c('And.intro'), E, h, w.a(w.c('Eq.refl', 0), w.a(w.b(4), w.b(0)), r(0)), w.c('True.intro'))
    for d in reversed(doms): t = w.pi(d, t); v = w.lam(d, v)
    w.claim(v, t)
def through_rule(with_axiom):
    def f(w):
        # `claimed` is True, and its proof only names Tree.rec, whose minors and rules speak of the axiom through Wrap
        tree(w, lambda w: w.c('Bad'), lambda w: w.ax('Bad', w.Prop)); big = w.c('Tree.rec', 0) if with_axiom == 'rec' else w.c('Tree.rec_1', 0) if with_axiom == 'rec_1' else w.c('Wrap.rec', 0, 0)
        # the recursor stands as an argument that is thrown away; its type is said by itself through a let that needs none
        T1 = w.sort(1); w.thm('use_', w.c('True'), w.a(w.lam(w.eq(w.sort(1), w.Prop, w.Prop, 2), w.c('True.intro')), w.refl(w.sort(1), w.Prop, 2))); Tr = w.c('Tree')
        # ∀ t : Tree, True by Tree.rec with True as motives
        t = w.c('True'); mt = w.lam(Tr, t); W = w.a(w.c('Wrap'), Tr); mw = w.lam(W, t); i = w.c('True.intro'); a = w.lam(W, w.lam(t, i)); b = w.lam(w.pi(w.c('what'), Tr), w.lam(w.pi(w.c('what'), t), i))
        names = {'rec': ('Tree.rec', Tr), 'rec_1': ('Tree.rec_1', W)}; n, D = names[with_axiom]
        w.thm('all', w.pi(D, t), w.lam(D, w.a(w.c(n, 0), mt, mw, a, b, w.b(0)))); w.claim(w.a(w.lam(w.pi(D, t), i), w.c('all')), t)
    return f
at('Truth', name='rule_rec_with_axiom')(through_rule('rec')); at('Truth', name='rule_rec_1_with_axiom')(through_rule('rec_1'))
def bare_rule(nested):
    def f(w):
        # Holder's constructor has a field of which only the type speaks of the axiom; the claim names nothing but the recursor
        w.ax('Bad', w.Prop); B = w.c('Bad'); H = w.c('Holder'); w.ind([('Holder', w.sort(1), [('Holder.plain', H), ('Holder.mk', w.pi(B, H))])])
        m = w.lam(H, w.c('True')); rec = w.c('Holder.rec', 0); T = w.c('True'); ty = w.pi(w.pi(H, w.Prop), w.pi(w.a(w.b(0), w.c('Holder.plain')), w.c('True')))
        # let r := @Holder.rec (fun _ => True) True.intro in True.intro : its type names Bad only by inference
        k = w.pi(w.pi(B, T), w.pi(H, T)) if not nested else None
        w.thm('any', w.sort(0) if False else T, w.a(w.lam(w.pi(w.pi(B, T), w.pi(H, T)), w.c('True.intro')), w.a(rec, m, w.c('True.intro')))); w.claim(w.c('any'), T)
    return f
at('Truth', name='rule_of_a_constructor_with_axiom')(bare_rule(False))
@at('Falsum')
def rule_named_nowhere_else(w):
    # Elim's only constructor holds False from the axiom; the claim takes it out by the recursor's rule
    w.ax('bad', w.false); E = w.c('Elim'); w.ind([('Elim', w.Prop, [('Elim.mk', w.pi(w.false, E))])]); w.thm('one', E, w.a(w.c('Elim.mk'), w.c('bad')))
    w.claim(w.a(w.c('Elim.rec', 0), w.lam(E, w.false), w.lam(w.false, w.b(0)), w.c('one')))
@at('Falsum')
def rule_stated_otherwise(w):
    # the file's own recursor for True gives False; the kernel's does not
    T = w.c('T'); w.ind([('T', w.Prop, [('T.mk', T)])]); d = json.loads(w.lines.pop()); t = w.pi(w.pi(T, w.Prop), w.pi(T, w.a(w.b(1), w.b(0)))); rhs = w.lam(w.pi(T, w.Prop), w.c('True.intro')); k = w.n('T.rec'); u = w.n('u')
    d['inductive']['recs'] = [{'name': k, 'levelParams': [], 'type': t, 'all': [w.n('T')], 'numParams': 0, 'numIndices': 0, 'numMotives': 1, 'numMinors': 0, 'rules': [{'ctor': w.n('T.mk'), 'nfields': 0, 'rhs': rhs}], 'k': False, 'isUnsafe': False}]
    w.put(d); w.claim(w.a(w.c('T.rec', 0), w.lam(T, w.false), w.c('T.mk')))
# ---- 5. numbers that repeat, skip or go back
def number(kind, how):
    def f(w):
        key = {'term': 'ie', 'name': 'in', 'level': 'il'}[kind]; true = w.c('True.intro'); tru = w.c('True'); no = w.false; w.n('claimed'); w.l(1)
        n = {'term': w.nt, 'name': w.nn, 'level': w.nl}[kind]; what = {'term': {'sort': 0}, 'name': {'str': {'pre': 0, 'str': 'x'}}, 'level': {'succ': 0}}[kind]
        i = {'repeat': n - 1, 'skip': n + 1, 'back': 1, 'zero': 0, 'negative': -1, 'wrap32': n + 2**32, 'wrap64': n + 2**64, 'wrap63': n - 2**63, 'text': str(n), 'far': 10**30, 'none': None, 'list': [n]}[how]
        w.put({**what, key: i}); w.claim(true, tru)
    return f
for k in ('term', 'name', 'level'):
    for h in ('repeat', 'skip', 'back', 'zero', 'negative', 'wrap32', 'wrap64', 'wrap63', 'text', 'far', 'none', 'list'): at('Truth', name=f'number_{k}_{h}')(number(k, h))
@at('Falsum')
def number_the_type_changes_after_its_use(w):
    # the claim is `T`, which was True when it was proven
    t = w.nt; w.put({'const': {'name': w.n('True'), 'us': []}, 'ie': t}); w.nt += 1; w.thm('step', t, w.c('True.intro')); w.put({'const': {'name': w.n('False'), 'us': []}, 'ie': t}); w.claim(w.c('step'), t)
@at('Falsum')
def number_of_false_is_true(w):
    k = w.n('False'); w.put({'in': k, 'str': {'pre': 0, 'str': 'True'}}); w.claim(w.c('True.intro'), w.false)
@at('Falsum')
def number_of_the_claim_goes_to_another(w):
    # a name restated after the declaration: `other : True` is called claimed
    o = w.n('other'); w.thm('other', w.c('True'), w.c('True.intro')); w.put({'in': o, 'str': {'pre': 0, 'str': 'claimed'}})
@at('Falsum')
def number_two_kinds_in_a_line(w):
    w.raw('{"const":{"name":%d,"us":[]},"ie":%d,"in":%d}' % (w.n('True.intro'), w.nt, w.nn)); w.nt += 1; w.claim(w.nt - 1)
@at('Falsum')
def number_line_that_also_declares(w):
    k, t, v = w.n('claimed'), w.false, w.c('True.intro'); w.raw('{"sort":0,"ie":%d,"thm":{"name":%d,"levelParams":[],"type":%d,"value":%d}}' % (w.nt, k, t, v)); w.nt += 1
@at('Falsum')
def number_declaration_in_front(w):
    k, t, v = w.n('claimed'), w.false, w.c('True.intro'); w.raw('{"thm":{"name":%d,"levelParams":[],"type":%d,"value":%d},"ie":%d}' % (k, t, v, w.nt)); w.nt += 1
@at('Falsum')
def number_as_in_the_statement(w):
    # numbers that only the statement's file has given
    w.put({'thm': {'name': w.n('claimed'), 'levelParams': [], 'type': w.false, 'value': w.nt + 50}})
@at('Falsum')
def number_from_nothing(w): w.lines = w.lines[:1]; w.put({'thm': {'name': 1, 'levelParams': [], 'type': 0, 'value': 0}})
@at('Falsum')
def number_level_twice_in_a_sort(w):
    # Sort of a level that is restated from u to 0
    w.put({'succ': 0, 'il': w.nl}); w.put({'param': w.n('u'), 'il': w.nl}); w.nl += 1; w.claim(w.c('True.intro'))
def flawed(text):
    def f(w): w.raw(text % {'n': w.nt, 'c': w.n('True.intro')}); w.nt += 1; w.claim(w.nt - 1, w.c('True'))
    return f
for k, t in {'by_a_fraction': '{"ie":%(n)d.0,"const":{"name":%(c)d,"us":[]}}', 'by_an_exponent': '{"ie":%(n)de0,"const":{"name":%(c)d,"us":[]}}', 'by_leading_zeros': '{"ie":00%(n)d,"const":{"name":%(c)d,"us":[]}}', 'by_a_plus': '{"ie":+%(n)d,"const":{"name":%(c)d,"us":[]}}'}.items(): at('Truth', name='number_' + k)(flawed(t))
at('Falsum', name='number_key_twice')(lambda w: (w.raw('{"ie":%d,"const":{"name":%d,"us":[]},"const":{"name":%d,"us":[]}}' % (w.nt, w.n('False'), w.n('True.intro'))), w.claim(w.nt)))
# ---- 6. the theorem twice
def twice(*parts):
    def f(w):
        for p in parts:
            if p == 'true': w.claim(w.c('True.intro'), w.c('True'))
            elif p == 'false': w.claim(w.c('True.intro'), w.false)
            elif p == 'itself': w.claim(w.c('claimed'))
            elif p == 'axiom': w.ax('claimed', w.false)
            elif p == 'opaque': w.opq('claimed', w.c('True'), w.c('True.intro'))
            elif p == 'def': w.df('claimed', w.c('True'), w.c('True.intro'))
            elif p == 'type': w.ind([('claimed', w.Prop, [('claimed.mk', w.c('claimed'))])])
            elif p == 'constructor': w.ind([('C', w.Prop, [('claimed', w.c('C'))])])
            elif p == 'recursor': w.ind([('D', w.Prop, [])]); 
            elif p == 'other': w.thm('other', w.false, w.c('claimed'))
    return f
for t in (('true', 'false'), ('true', 'itself'), ('axiom', 'itself'), ('axiom', 'false'), ('opaque', 'itself'), ('def', 'itself'), ('def', 'false'), ('type', 'itself'), ('constructor', 'itself'), ('false', 'true'), ('true', 'axiom'), ('axiom',), ('type',), ('constructor',), ('def',), ('true',), ('axiom', 'other')):
    at('Falsum', name='twice_' + '_'.join(t))(twice(*t))
at('Truth', name='twice_the_same')(twice('true', 'true')); at('Truth', name='twice_first_an_axiom')(lambda w: (w.ax('claimed', w.c('True')), w.claim(w.c('True.intro'), w.c('True')))); at('Truth', name='twice_then_an_axiom')(lambda w: (w.claim(w.c('True.intro'), w.c('True')), w.ax('claimed', w.c('True'))))
at('Falsum', name='twice_in_a_block')(lambda w: (w.claim(w.c('True.intro'), w.c('True')), w.ind([('X', w.false, []), ('claimed', w.Prop, [])])))
# ---- 7. the file around it
at('Truth', name='ok_honest')(twice('true'))
at('Falsum', name='file_second_description')(lambda w: (w.raw('{"meta":{"exporter":{"name":"x"}}}'), w.claim(w.c('True.intro'))))
def firstline(w): k, t, v = w.n('claimed'), w.false, w.c('True.intro'); w.claim(v); l = w.lines.pop(); w.lines[0] = '{"meta":{},' + l[1:]
at('Falsum', name='file_claim_in_the_description')(firstline)
at('Falsum', name='file_nothing_but_the_description')(lambda w: w.lines.__delitem__(slice(1, None)))
at('Falsum', name='file_two_claims_in_a_line')(lambda w: w.raw('{"thm":%s,"thm":%s}' % tuple(json.dumps({'name': w.n('claimed'), 'levelParams': [], 'type': t, 'value': w.c('True.intro')}) for t in (w.false, w.c('True')))))
at('Falsum', name='file_a_theorem_without_proof')(lambda w: w.put({'thm': {'name': w.n('claimed'), 'levelParams': [], 'type': w.false}}))
at('Falsum', name='file_a_second_type')(lambda w: w.raw('{"thm":{"name":%d,"levelParams":[],"type":%d,"type":%d,"value":%d}}' % (w.n('claimed'), w.c('True'), w.false, w.c('True.intro'))))
at('Falsum', name='file_carriage_returns')(lambda w: (w.claim(w.c('True.intro'), w.c('True')), w.lines.append('\r{"axiom":{"name":%d,"levelParams":[],"type":%d}}\r' % (w.n('claimed'), w.false))))
at('Falsum', name='file_zero_byte_ends_a_line')(lambda w: (w.claim(w.c('True.intro')), w.lines.append(w.lines.pop() + '\0{"thm":1}')))
# ---- again, with proofs that the kernel accepts, so that only the comparison is left
def honest_beside(f0):
    """The claim is True and its proof honest; what the kernel knows by its name is another one all the same."""
    def f(w): f0(w); w.claim(w.c('True.intro'), w.c('True'))
    return f
def as_kind(op, how):
    def f(w):
        N = w.Nat; T = w.pi(N, w.pi(N, N)); K = w.lam(N, w.lam(N, w.nat(77))); k = 'Nat.' + op
        {'opaque': lambda: w.opq(k, T, K), 'axiom': lambda: w.ax(k, T), 'constructor': lambda: w.ind([('Q', w.sort(1), [(k, w.pi(N, w.pi(N, w.c('Q'))))])]), 'type': lambda: w.ind([(k, w.sort(1), [])]), 'theorem': lambda: w.thm(k, w.c('True'), w.c('True.intro')), 'definition': lambda: w.df(k, T, K)}[how]()
    return f
for op in list(VALUE):
    for how in ('opaque', 'axiom', 'constructor', 'type', 'theorem', 'definition'): at('Truth', name=f'beside_{op}_as_{how}')(honest_beside(as_kind(op, how)))
def beside_nat(ctors):
    def f(w): nothing(w); N = w.c('Nat'); w.ind([('Nat', w.sort(1), ctors(w, N))]); need(w)
    return f
P = lambda w, N: w.pi(N, N)
for k, c in {'another_order': lambda w, N: [('Nat.succ', P(w, N)), ('Nat.zero', N)], 'a_third': lambda w, N: [('Nat.zero', N), ('Nat.succ', P(w, N)), ('Nat.more', N)], 'other_names': lambda w, N: [('Nat.none', N), ('Nat.next', P(w, N))], 'two_before': lambda w, N: [('Nat.zero', N), ('Nat.succ', w.pi(N, w.pi(N, N)))]}.items():
    at('Truth', name='beside_nat_with_' + k)(honest_beside(beside_nat(c)))
def lone(name, f):
    def g(w): nothing(w); f(w); (has(w, 'True') or w.ind([('True', w.Prop, [('True.intro', w.c('True'))])]))
    at('Truth', name='beside_' + name)(honest_beside(g))
lone('zero_as_type', lambda w: w.ind([('Nat.zero', w.Prop, [])])); lone('bool_of_three', lambda w: w.ind([('Bool', w.sort(1), [('Bool.false', w.c('Bool')), ('Bool.true', w.c('Bool')), ('Bool.more', w.c('Bool'))])]))
lone('bool_in_another_order', lambda w: w.ind([('Bool', w.sort(1), [('Bool.true', w.c('Bool')), ('Bool.false', w.c('Bool'))])])); lone('bool_as_proposition', lambda w: w.ind([('Bool', w.Prop, [('Bool.false', w.c('Bool')), ('Bool.true', w.c('Bool'))])]))
lone('true_as_definition', lambda w: (w.ind([('B', w.sort(1), [('b', w.c('B'))])]), w.df('Bool.true', w.c('B'), w.c('b'))))
for n in ('String', 'String.ofList', 'List', 'List.nil', 'List.cons', 'Char', 'Char.ofNat', 'Quot', 'Quot.mk', 'Quot.lift', 'Quot.ind', 'Eq', 'Lean.reduceBool', 'Lean.reduceNat', 'Nat', 'Nat.succ', 'Nat.beq', 'Nat.ble', 'Bool', 'Bool.false'): lone(n.replace('.', '_') + '_as_definition', lambda w, n=n: w.df(n, w.sort(1), w.Prop)); lone(n.replace('.', '_') + '_as_axiom', lambda w, n=n: w.ax(n, w.Prop))
def same(how):
    def f(w):
        N = w.Nat; {'df': lambda: w.df('low', N, S(w, Z(w))), 'opq': lambda: w.opq('low', N, Z(w)), 'ax': lambda: w.ax('low', N), 'thm': lambda: w.df('low', N, Z(w)), 'dup': lambda: w.df('low', N, Z(w), ['u'])}[how](); low = w.c('low', 0) if how == 'dup' else w.c('low')
        w.df('middle', N, low); w.df('high', N, w.c('middle')); w.claim(w.refl(N, w.c('high')), w.eq(N, w.c('high'), w.c('high')))
    return f
for h in ('df', 'opq', 'ax', 'dup'): at('Same', name='same_statement_other_low_' + h)(same(h))
at('Same', name='ok_same')(same('thm'))
def order(ctors, sort=1):
    def f(w):
        K = w.c('Kind'); w.ind([('Kind', w.sort(sort), [(c, K) for c in ctors])]); no, T = w.false, w.c('True'); m = w.lam(K, w.Prop)
        w.df('isA', w.pi(K, w.Prop), w.lam(K, w.a(w.c('Kind.rec', 1), m, *[T, no, T][:len(ctors)], w.b(0)))); w.claim(w.c('True.intro'), w.a(w.c('isA'), w.c('Kind.b')))
    return f
at('Order', name='kind_swapped_the_recursor_too')(order(['Kind.b', 'Kind.a']))
@at('Truth')
def rule_whose_axiom_the_proof_never_names(w):
    # Bad stands in the constructors' types alone; the proof names Holder.rec, Other and Other.mk
    w.ax('Bad', w.Prop); B = w.c('Bad'); T1 = w.sort(1); H, O = w.c('Holder'), w.c('Other'); w.ind([('Holder', T1, [('Holder.mk', w.pi(B, H))])]); w.ind([('Other', T1, [('Other.mk', w.pi(B, O))])])
    w.claim(w.a(w.lam(w.pi(H, O), w.c('True.intro')), w.lam(H, w.a(w.c('Holder.rec', 1), w.lam(H, O), w.c('Other.mk'), w.b(0)))), w.c('True'))
def loose_eq(w):
    s = w.sort('u'); E = w.c('Eq', 'u'); w.ind([('Eq', w.pi(s, w.pi(w.b(0), w.pi(w.b(1), w.Prop))), [('Eq.refl', w.pi(s, w.pi(w.b(0), w.a(E, w.b(1), w.b(0), w.b(0))))), ('Eq.any', w.pi(s, w.pi(w.b(0), w.pi(w.b(1), w.a(E, w.b(2), w.b(1), w.b(0))))))])], 2, ['u'])
lone('eq_with_two_proofs', loose_eq)
if __name__ == '__main__':
    mini, whole, out = sys.argv[1:4]; os.makedirs(out, exist_ok=True); done = 0
    for name, (base, f) in A.items():
        if sys.argv[4:] and name.split('@')[0] not in sys.argv[4:]: continue
        w = F({'mini': mini, 'whole': whole}[base])
        try: f(w)
        except Exception as e: print('✗ not written', name, repr(e)); continue
        w.write(f'{out}/{name}.ndjson'); done += 1
    print(done, 'files')
```

</details>
