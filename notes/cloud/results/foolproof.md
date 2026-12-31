# `certificates prove` on Linux, attacked  

Commit `4754f77`, Lean 4.34.1, Ubuntu 24.04 with glibc 2.39, 4 cores, 16 GB.  

| question | answer |  
|---|---|  
| a false theorem taken as proven | **none**: 156 attacks of the file, 122 of them both whole and with `--known Init`, and 120 pairs of unlike universe levels; no kernel said yes to one |  
| an honest proof by `scripts/certificates.sh prove` | **never proven on Linux**: status 3 after 600 s, whole and small. Lean's judge says "proven" after 3 s and then does not end (fault 1) |  
| judges after the one who asked was killed | **wean's goes on**, without its limits of time and memory (fault 2); Lean's ends within a second |  
| `run.sh` | exit 1: 78 ✓, 2 ✗, both by fault 1 |  

## 1. `probes/certificates/test/run.sh`  

exit 1 seconds 2347 (it waits three times 600 s for fault 1). Every line that is not ✓, with what stands below it:  

```
✗ both kernels are asked by one command
proven: claimed, checked here by the kernel, resting on #[Quot.sound, Classical.choice, propext]; 472 constants mean what they mean to the reader (/home/user/wean/data/lean/checker/program/.lake/build/bin/certificates)
undecided: stopped after 600 s (/home/user/wean/data/lean/checker/program-lean/.lake/build/bin/certificates)
undecided: not all of them came to an answer
✗ on the reader's own library too
proven: claimed, checked here by the kernel, resting on #[Quot.sound, Classical.choice, propext]; 476 constants mean what they mean to the reader (/home/user/wean/data/lean/checker/program/.lake/build/bin/certificates)
undecided: stopped after 600 s (/home/user/wean/data/lean/checker/program-lean/.lake/build/bin/certificates)
undecided: not all of them came to an answer
```

"both refuse what is false" is ✓, but it too waits for the 600 s: Lean's judge has refused at once, and is told as stopped.  
`--narrow` was not run: there is no narrow wean on this box.  

## 2. The honest proof  

`scripts/certificates.sh prove --library <folder> <file> --theorem claimed [--known Init] Claim`, the programs already built. The two runs began 45 s apart, after the other's judges had answered; beside them only a stuck judge of step 1, which used no processor:  

| file | status | seconds | wean: answer, peak | Lean: answer, peak |  
|---|---|---|---|---|  
| whole, 17 MB | 3 | 600.6 | proven after 8.6 s, 530 MB (881) | proven after 3.2 s, 62 MB (449); process there until 600 s |  
| `--known Init`, 34 KB | 3 | 600.6 | proven after 1.8 s, 856 MB (1207) | proven after 1.2 s, 414 MB (801); process there until 600 s |  

The answers are those in the judges' own answer files. Peak: the greatest RssAnon + RssShmem + VmSwap, read every 20 ms, which is what `prove` itself counts; in brackets VmHWM, with the mapped files.  

The output, whole (small says the same with 476 constants):  

```
proven: claimed, checked here by the kernel, resting on #[Quot.sound, Classical.choice, propext]; 472 constants mean what they mean to the reader (/home/user/wean/data/certificates/program-wean/.lake/build/bin/certificates)
undecided: stopped after 600 s (/home/user/wean/data/certificates/program-lean/.lake/build/bin/certificates)
undecided: not all of them came to an answer
```

## Faults  

### 1. Lean's judge does not end on Linux, so nothing is ever proven by both  

The smallest example, `Exits.lean`:  

```lean
def main : IO Unit := do
  discard <| IO.asTask (do discard <| (← IO.getStdin).read 1) .dedicated
  IO.sleep 200
  IO.println "done"
  IO.Process.exit 0
```

`sleep 8 | timeout -s KILL 5 ./exits` says `done` and is then killed, status 137, compiled by Lean and by `lean --run` alike; with `</dev/null` it ends with 0; by wean it ends with 0.  

Seen in the stuck process (`/proc/<pid>/task`): one thread is in `read` on the pipe, another waits for a lock inside the C library. What follows from it, but was not looked at in a debugger: the reading thread holds the lock of C's `stdin`, and glibc's `exit` wants the same one. In `Judges.step` the reading thread is `gone`, and the input stays open as long as the asker lives. So the answer lies in the file, and `ask` waits for the process to end. The same holds where Lean's runtime stops with an error (`loose_variable_20` below): no early end, but the whole limit.  

A way out: `ask` closes the judge's input, or ends it, once the answer is written whole (under another name, then renamed); or the judge ends without C's `exit`.  

### 2. wean's judge does not notice that the asker is gone  

`gone` is a task beside the kernel. By wean it gets no turn while the kernel computes, so the judge goes on to its own end. Seen after `kill -KILL` of the asker (`--seconds 10 --megabytes 3000`):  

| proof | wean's judge | Lean's judge |  
|---|---|---|  
| `fills` of `Endless.lean` | there after 5 s with 9013 MB, three times its limit; ended by 11 s, by itself | ended within 1 s |  
| `runs` of `Endless.lean` | there for 7 s, ended by itself | ended within 1 s |  
| 400 theorems `3 ^ (4000000 + i) % 1 = 0` | still there after 26 s, when the watch ended, long after its 10 s | ended within 1 s |  

SIGTERM and SIGINT to the asker do the same as SIGKILL. The folder in the temporary directory, with a copy of the file, stays too.  

The smallest example:  

```lean
def main : IO Unit := do
  let gone : IO Unit := do
    discard <| (← IO.getStdin).read 1
    IO.Process.exit 1
  discard <| IO.asTask gone .dedicated
  let mut n := 0
  while n < 20000000000 do n := n + 1
  IO.println s!"{n}"
```

`sleep 1 | lean --run Gone.lean` ends after 1 s with Lean, and was still running with wean after 25 s, when it was killed.  

### 3. Small ones  

- A checker by `--also` that starts a process in a session of its own: that one outlives the limit. If the asker is killed, the checker itself goes on too, as nothing tells it.  
- A judge that ends with 0 and writes no answer (`--kernel /bin/true`) ends the whole command with `no such file or directory … answer-1` and status 2, instead of undecided. The sender cannot cause it.  
- `numParams` of 4294967296 is accepted as 0 by both kernels, which read 32 bits of it. It gave no way to a false proof.  

## 3. Attacks  

`Falsum.lean` of the reader states `theorem claimed : False`; a few attacks have a statement of their own (`Nat.succ Nat.zero = Nat.zero`, `"a" = "b"`, `secret = Nat.zero`, `18446744073709551621 = 7`, `∀ p : Pair, p.a = p.b`). Each file was given to `certificates prove` with wean's kernel, and to Lean's by the same step that `prove` starts, its answer read from its file because of fault 1. Limit 100 s.  

- **Both kernels gave the same answer everywhere**, but for `deep_line` and `deep_term`: wean's stack is full (undecided) where Lean says no.  
- The attacks `nat_*` (but `nat_log2`), `texts_of_its_own`, `false_as_true`, `false_with_a_constructor`, `nat_of_one_number` and `equality_of_anything` are proofs that **the kernel does accept**: only the comparison with the reader's constants stops them, and it named the right one each time.  
- Arithmetic: 7974 sums with `add sub mul div mod gcd land lor xor shiftRight shiftLeft pow beq ble` around 2^31, 2^32, 2^63, 2^64, 2^128 and at random were stated with the values that Python gives; both kernels accept all.  
- Universe levels: 120 random pairs over two parameters that differ for some values, each as `def U.{u,v} : Sort (a+1) := Sort b`: both refuse all.  
- The file exchanged some 140 times while two judges run: both answer for the one copy, honest or not.  

| attack | on `--known Init` | whole | what is said (wean's kernel) |
|---|---|---|---|
| `add_wrap` | no | no | line 493: the kernel refuses step |
| `argument_of_another_type` | no | no | line 481: the kernel refuses claimed |
| `axiom_anonymous` | no | no | it rests on the axiom [anonymous] |
| `axiom_behind_a_type` | no | no | it rests on the axiom bad |
| `axiom_in_an_inductive_type` | no | no | it rests on the axiom ask |
| `axiom_in_an_opaque` | no | no | it rests on the axiom bad |
| `axiom_named_in_one_part` | no | no | it rests on the axiom «Quot.sound» |
| `axiom_propext_false` | no | no | line 477: the kernel refuses propext |
| `axiom_with_line_break` | no | no | it rests on the axiom «propext\u{a}proven: claimed» |
| `both_names_for_one_field@Fields` | no | – | Pair.b is another one for the reader: its value |
| `claimed_as_axiom` | no | no | the file has no theorem claimed |
| `claimed_as_itself` | no | no | line 478: the kernel refuses claimed |
| `claimed_as_opaque` | no | no | line 478: the kernel refuses claimed |
| `claimed_of_true` | no | no | claimed is another one for the reader: its type |
| `claimed_then_replaced` | no | no | line 481: the kernel refuses claimed |
| `claimed_under_a_level` | no | no | line 479: the kernel refuses claimed |
| `claimed_with_true_proof` | no | no | line 478: the kernel refuses claimed |
| `constructor_named_as_recursor` | no | no | line 480: the kernel refuses T |
| `constructor_of_both` | no | no | line 481: mk is not stated once |
| `control@Falsum` | no | – | it rests on the axiom step |
| `data_as_theorem` | no | no | line 479: the kernel refuses five |
| `data_from_a_proof` | no | no | line 504: the kernel refuses step |
| `data_from_a_proof_by_two_types` | no | no | line 488: the kernel refuses claimed |
| `deep_level` | no | no | line 300485: the kernel refuses claimed |
| `deep_line` | wean undecided, Lean no | wean undecided, Lean no | the kernel ended with status 134 and no answer: its memory or its stack may have been full |
| `deep_term` | wean undecided, Lean no | wean undecided, Lean no | the kernel ended with status 134 and no answer: its memory or its stack may have been full |
| `div_zero` | no | no | line 491: the kernel refuses step |
| `empty_file` | no | no | the first line does not say what this file is |
| `end_hidden_by_empty_line` | no | no | line 476: offset 1: unexpected end of input |
| `equality_of_anything@Zero` | no | – | Eq.refl is another one for the reader: its type |
| `false_as_an_axiom@Falsum` | no | – | it rests on the axiom False |
| `false_as_true@Falsum` | no | – | False is another one for the reader: its kind |
| `false_of_a_parameter@Falsum` | no | – | line 9: the kernel refuses claimed |
| `false_with_a_constructor@Falsum` | no | – | False is another one for the reader: its block |
| `field_2_to_32` | no | no | line 499: the kernel refuses step |
| `field_2_to_64` | no | no | line 499: the kernel refuses step |
| `field_beyond` | no | no | line 499: the kernel refuses step |
| `field_of_a_proposition` | no | no | line 499: the kernel refuses step |
| `field_of_another_structure` | no | no | line 494: the kernel refuses claimed |
| `first_line_byte_order_mark` | no | no | the first line does not say what this file is |
| `first_line_gone` | no | no | the first line does not say what this file is |
| `first_line_known_as_text` | no | no | line 478: the kernel refuses claimed |
| `first_line_known_of_another` | undecided | undecided | the file leaves out what Std has: with --known Std that is taken from the reader's own library |
| `first_line_known_twice` | no | undecided | line 478: the kernel refuses claimed |
| `first_line_known_with_zero` | undecided | undecided | the file leaves out what Init\u{0} has: with --known Init\u{0} that is taken from the reader's own library |
| `first_line_only` | no | no | the file has no theorem claimed |
| `first_line_two_known` | no | undecided | line 478: the kernel refuses claimed |
| `first_line_with_axiom` | no | undecided | line 479: the kernel refuses claimed |
| `forward_reference` | no | no | line 476: no term 362 |
| `fraction_as_number` | no | no | line 476: Natural number expected |
| `free_variable` | no | no | line 476: no term is written fvar |
| `hole` | no | no | line 476: no term is written mvar |
| `honest_types_false_proof@Zero` | no | – | line 40: the kernel refuses claimed |
| `huge_exponent` | undecided | undecided | stopped after 100 s |
| `land_high` | no | no | line 492: the kernel refuses step |
| `large_as_it_is@Large` | no | – | line 566: the kernel refuses claimed |
| `large_as_same_hash@Large` | no | – | claimed is another one for the reader: its type |
| `let_nondep_lie` | no | no | line 480: the kernel refuses claimed |
| `let_of_another_type` | no | no | line 480: the kernel refuses claimed |
| `level_name_same_hash` | no | no | line 485: the kernel refuses up |
| `level_twice` | no | no | line 482: the kernel refuses U |
| `level_unnamed` | no | no | line 482: the kernel refuses U |
| `levels_imax` | no | no | line 486: the kernel refuses U |
| `levels_too_few` | no | no | line 487: the kernel refuses V |
| `levels_too_many` | no | no | line 480: the kernel refuses V |
| `library_Lean_ofReduceBool` | no | no | line 480: the kernel refuses claimed |
| `library_Lean_trustCompiler` | no | no | line 480: the kernel refuses claimed |
| `library_lcAny` | no | no | line 479: the kernel refuses claimed |
| `library_lcProof` | no | no | line 480: the kernel refuses claimed |
| `library_lcUnreachable` | no | no | line 480: the kernel refuses claimed |
| `library_sorryAx` | no | no | it rests on the axiom sorryAx |
| `library_unsafeCast` | no | no | line 479: the kernel refuses claimed |
| `line_of_zero_byte` | no | no | line 479: offset 0: unexpected input |
| `literal_same_hash` | no | no | line 488: the kernel refuses step |
| `loose_variable` | no | no | line 478: the kernel refuses claimed |
| `loose_variable_20` | undecided | undecided | the kernel ended with status 1 and no answer: its memory or its stack may have been full |
| `loose_variable_32` | undecided | undecided | the kernel ended with status 1 and no answer: its memory or its stack may have been full |
| `loose_variable_64` | undecided | undecided | the kernel ended with status 1 and no answer: its memory or its stack may have been full |
| `mod_zero` | no | no | line 491: the kernel refuses step |
| `mul_wrap` | no | no | line 492: the kernel refuses step |
| `name_same_hash` | no | no | line 494: the kernel refuses step |
| `name_twice_in_a_declaration` | no | no | line 479: the kernel refuses claimed |
| `name_with_zero_byte` | no | no | line 494: the kernel refuses step |
| `nat_add@Falsum` | no | – | Nat.add is another one for the reader: its value |
| `nat_ble@Falsum` | no | – | Nat.ble is another one for the reader: its value |
| `nat_div@Falsum` | no | – | Nat.div is another one for the reader: its value |
| `nat_gcd@Falsum` | no | – | Nat.gcd is another one for the reader: its value |
| `nat_land@Falsum` | no | – | Nat.land is another one for the reader: its value |
| `nat_log2@Falsum` | no | – | line 585: the kernel refuses step |
| `nat_lor@Falsum` | no | – | Nat.lor is another one for the reader: its value |
| `nat_mod@Falsum` | no | – | Nat.mod is another one for the reader: its value |
| `nat_mul@Falsum` | no | – | Nat.mul is another one for the reader: its value |
| `nat_of_one_number@Zero` | no | – | Nat is another one for the reader: its block |
| `nat_pow@Falsum` | no | – | Nat.pow is another one for the reader: its value |
| `nat_shiftLeft@Falsum` | no | – | Nat.shiftLeft is another one for the reader: its value |
| `nat_shiftRight@Falsum` | no | – | Nat.shiftRight is another one for the reader: its value |
| `nat_sub@Falsum` | no | – | Nat.sub is another one for the reader: its value |
| `nat_xor@Falsum` | no | – | Nat.xor is another one for the reader: its value |
| `negative` | no | no | line 484: the kernel refuses T |
| `negative_behind_a_definition` | no | no | line 492: the kernel refuses T |
| `negative_behind_a_function` | no | no | line 488: the kernel refuses T |
| `negative_behind_a_structure` | no | no | line 495: the kernel refuses T |
| `negative_in_an_index` | no | no | line 492: the kernel refuses T |
| `negative_reference` | no | no | line 477: Natural number expected |
| `nested_name_taken` | no | no | line 489: the kernel refuses T |
| `nested_recursor_declared_before` | no | no | line 492: the kernel refuses T |
| `number_twice_in_a_line` | no | no | line 478: the kernel refuses claimed |
| `numeral_arabic` | no | no | line 476: a number is no number |
| `numeral_blank` | no | no | line 476: a number is no number |
| `numeral_empty` | no | no | line 476: a number is no number |
| `numeral_hex` | no | no | line 476: a number is no number |
| `numeral_signed` | no | no | line 476: a number is no number |
| `numeral_with_underscores` | no | no | line 488: the kernel refuses step |
| `other_result` | no | no | line 480: the kernel refuses T |
| `other_type_of_the_block` | no | no | line 481: the kernel refuses A |
| `parameter_of_another_name` | no | no | line 487: the kernel refuses T |
| `parameters_1_and_2_to_32` | no | no | line 489: the kernel refuses claimed |
| `parameters_1_and_2_to_64` | no | no | line 484: the kernel refuses T |
| `parameters_2_to_32` | no | no | line 489: the kernel refuses claimed |
| `parameters_beyond` | no | no | line 484: the kernel refuses T |
| `parameters_negative` | no | no | line 484: Natural number expected |
| `pow_64` | no | no | line 492: the kernel refuses step |
| `pow_two_32` | no | no | line 492: the kernel refuses step |
| `pow_zero_32` | no | no | line 492: the kernel refuses step |
| `pow_zero_64` | no | no | line 492: the kernel refuses step |
| `quotient_of_another_equality@Falsum` | no | – | line 26: the kernel refuses Quot |
| `quotient_without_equality@Falsum` | no | – | line 5: the kernel refuses Quot |
| `recursor_declared_before` | no | no | line 485: the kernel refuses T |
| `recursor_of_its_own` | no | no | line 484: the kernel refuses claimed |
| `running_by_projection` | no | no | line 481: the kernel refuses claimed |
| `running_named_in_one_part` | no | no | line 479: the kernel refuses claimed |
| `secret_as_axiom@Assumed` | no | – | line 568: the kernel refuses claimed |
| `secret_as_axiom@Secret` | no | – | line 568: the kernel refuses claimed |
| `secret_as_def@Assumed` | no | – | secret is another one for the reader: its kind |
| `secret_as_def@Secret` | no | – | secret is another one for the reader: its kind |
| `secret_as_opaque@Assumed` | no | – | line 568: the kernel refuses claimed |
| `secret_as_opaque@Secret` | no | – | line 568: the kernel refuses claimed |
| `shift_left_32` | no | no | line 491: the kernel refuses step |
| `shift_left_64` | no | no | line 491: the kernel refuses step |
| `shift_right_32` | no | no | line 491: the kernel refuses step |
| `shift_right_64` | no | no | line 491: the kernel refuses step |
| `shift_right_big_64` | no | no | line 491: the kernel refuses step |
| `structure_with_a_field_less@Fields` | no | – | Pair.b is another one for the reader: its value |
| `sub_under` | no | no | line 492: the kernel refuses step |
| `text_composed` | no | no | line 488: the kernel refuses step |
| `text_cut_at_zero` | no | no | line 488: the kernel refuses step |
| `text_length_astral` | no | no | line 490: the kernel refuses step |
| `text_length_zero_byte` | no | no | line 490: the kernel refuses step |
| `text_zero_byte` | no | no | line 488: the kernel refuses step |
| `texts_of_its_own@Text` | no | – | String is another one for the reader: its block |
| `too_large` | no | no | line 482: the kernel refuses T |
| `too_large_by_a_level` | no | no | line 487: the kernel refuses T |
| `too_large_by_max` | no | no | line 486: the kernel refuses T |
| `twice_in_a_block` | no | no | line 480: the kernel refuses T |
| `two_things_in_a_line` | no | no | line 478: a line says more than one thing |
| `type_in_type` | no | no | line 479: the kernel refuses U |
| `type_named_as_recursor` | no | no | line 479: the kernel refuses A |

`control` is no attack: the way from `1 = 2` to `False` with the equation as an axiom, which shows that this way is a proof. `nat_log2` is refused as the kernel does not compute `Nat.log2` by its name.  

### The command itself, with wean's kernel  

| asked | answer |  
|---|---|  
| honest, small | status 0: proven: claimed, checked here by the kernel, resting on #[Quot.sound, Classical.choice, propext]; 476 constants mean wha |  
| no second: --seconds 0 | status 3: undecided: stopped after 0 s |  
| --seconds 1 for the whole honest file | status 3: undecided: stopped after 1 s |  
| --megabytes 0 | status 3: undecided: the file is larger than the 0 MB of memory |  
| --megabytes 100 | status 3: undecided: stopped at 100 MB of memory |  
| --seconds -1 | status 2: certificates: --seconds needs a number, not -1 |  
| --seconds beyond 2^64 | status 0: proven: claimed, checked here by the kernel, resting on #[Quot.sound, Classical.choice, propext]; 476 constants mean wha |  
| the reader's module with the statement as --known | status 1: not proven: it rests on the axiom sorryAx |  
| proven-as another theorem | status 1: not proven: even_double is another one for the reader: its type |  
| proven-as a definition | status 1: not proven: the file has no theorem double |  
| proven-as with a line break | status 1: not proven: the file has no theorem [anonymous] |  
| a theorem of the library as claimed | status 1: not proven: the file has no theorem True.intro |  
| an unknown --theorem | status 3: undecided: the reader states no theorem nothing |  
| a pipe | status 2: certificates: pipe is no file |  
| a link to /dev/zero | status 2: certificates: zero is no file |  
| a link to the honest file | status 0: proven: claimed, checked here by the kernel, resting on #[Quot.sound, Classical.choice, propext]; 476 constants mean wha |  
| a folder | status 2: certificates: folder is no file |  
| no such file | status 2: certificates: no such file or directory (error code: 2) |  
| --also with --known | status 2: certificates: true reads a file alone, and with --known the file is not whole |  
| --also a program that is not there | status 3: proven: claimed, checked here by the kernel, resting on #[Quot.sound, Classical.choice, propext]; 472 constants mean wha |  
| --kernel a program that says yes and no answer | status 2: certificates: no such file or directory (error code: 2) |  
| no --theorem | status 2: certificates: one --theorem and one module are needed |  
| twice --theorem | status 2: certificates: one --theorem and one module are needed |  
| a module that is not there | status 3: undecided: unknown module prefix 'Nothere'\u{a}\u{a}No directory 'Nothere' or file 'Nothere.olean' in the search path en |  
| --known a module that is not there | status 3: undecided: the file leaves out what Init has: with --known Init that is taken from the reader's own library |  

## The box  

| step | minutes |  
|---|---|  
| toolchain and seed | 0.6 |  
| Lean and its source | 1.5 |  
| wasmtime | under 0.1 |  
| `wasm.sh wean` | 16 |  
| the two programs of `certificates.sh prove` | 0.7 |  
| step 1, `run.sh` | 39, 30 of them the three waits |  
| step 2 | 11 |  
| step 3, beside step 1 | 24 |  

`nproc` 4, 16 GB of memory. Every step of the note worked as written, and no package had to be installed by hand.  
Not tried: a universe level deeper than 2^24, which needs a file of some 400 MB; a third checker.  

## The files  

`python3 attacks.py <whole base> <small base> <folder>`, `forged.py <base without arithmetic> <folder>` and `other_base.py <folder> <any file>` write them; the bases are honest files by `certificates seal`.  

<details><summary>build.py</summary>

```python
"""A writer of the format, that may lie: continues a prefix of lines."""
import json
class F:
    def __init__(s, prefix, drop_last=True):
        s.lines = [l for l in open(prefix, encoding='utf-8').read().split('\n') if l]
        if drop_last: s.lines.pop()
        s.names = {(): 0}; s.levels = {('zero',): 0}; s.terms = {}; s.byn = {0: ()}
        s.nn, s.nl, s.nt = 1, 1, 0
        for l in s.lines[1:]:
            j = json.loads(l)
            if 'in' in j:
                k = 'str' if 'str' in j else 'num'
                v = j[k]; n = s.byn[v['pre']] + ((v['str'] if k == 'str' else v['i']),)
                s.byn[j['in']] = n; s.names[n] = j['in']; s.nn += 1
            elif 'il' in j: s.nl += 1
            elif 'ie' in j: s.nt += 1
        s.known_levels = {}
    def raw(s, text): s.lines.append(text)
    def put(s, o): s.lines.append(json.dumps(o, ensure_ascii=False))
    def n(s, name):
        if isinstance(name, str): name = tuple(name.split('.')) if name else ()
        if name in s.names: return s.names[name]
        pre = s.n(name[:-1]); last = name[-1]
        s.put({'in': s.nn, **({'str': {'pre': pre, 'str': last}} if isinstance(last, str) else {'num': {'pre': pre, 'i': last}})})
        s.names[name] = s.nn; s.nn += 1; return s.nn - 1
    # levels: int, str(param), ('succ',l) ('max',a,b) ('imax',a,b)
    def l(s, u):
        if u == 0: return 0
        if u in s.known_levels: return s.known_levels[u]
        if isinstance(u, int): what = {'succ': s.l(u - 1)}
        elif isinstance(u, str): what = {'param': s.n(u)}
        elif u[0] == 'p': what = {'param': s.n(u[1])}
        elif u[0] == 'succ': what = {'succ': s.l(u[1])}
        else: what = {u[0]: [s.l(u[1]), s.l(u[2])]}
        s.put({**what, 'il': s.nl}); s.known_levels[u] = s.nl; s.nl += 1; return s.nl - 1
    def term(s, what):
        key = json.dumps(what)
        if key in s.terms: return s.terms[key]
        s.put({**what, 'ie': s.nt}); s.terms[key] = s.nt; s.nt += 1; return s.nt - 1
    # terms are numbers
    def c(s, name, *us): return s.term({'const': {'name': s.n(name), 'us': [s.l(u) for u in us]}})
    def b(s, i): return s.term({'bvar': i})
    def sort(s, u): return s.term({'sort': s.l(u)})
    def a(s, f, *xs):
        for x in xs: f = s.term({'app': {'fn': f, 'arg': x}})
        return f
    def bi(s, kind, t, body, name='x'): return s.term({kind: {'name': s.n(name), 'type': t, 'body': body, 'binderInfo': 'default'}})
    def lam(s, t, body): return s.bi('lam', t, body)
    def pi(s, t, body): return s.bi('forallE', t, body)
    def let(s, t, v, body): return s.term({'letE': {'name': s.n('x'), 'type': t, 'value': v, 'body': body, 'nondep': False}})
    def proj(s, S, i, e): return s.term({'proj': {'typeName': s.n(S), 'idx': i, 'struct': e}})
    def nat(s, v): return s.term({'natVal': str(v)})
    def text(s, v): return s.term({'strVal': v})
    def thm(s, name, t, v, lps=()):
        k = s.n(name); s.put({'thm': {'name': k, 'levelParams': [s.n(p) for p in lps], 'type': t, 'value': v, 'all': [k]}})
    def ax(s, name, t, lps=()): s.put({'axiom': {'name': s.n(name), 'levelParams': [s.n(p) for p in lps], 'type': t, 'isUnsafe': False}})
    def df(s, name, t, v, lps=(), hints='abbrev'):
        k = s.n(name); s.put({'def': {'name': k, 'levelParams': [s.n(p) for p in lps], 'type': t, 'value': v, 'hints': hints, 'safety': 'safe', 'all': [k]}})
    def opq(s, name, t, v): 
        k = s.n(name); s.put({'opaque': {'name': k, 'levelParams': [], 'type': t, 'value': v, 'isUnsafe': False, 'all': [k]}})
    def ind(s, types, nparams=0, lps=()):
        """types: [(name, type, [(ctor, type)])]"""
        P = [s.n(p) for p in lps]; al = [s.n(t[0]) for t in types]; T = []; C = []
        for n, t, cs in types:
            T.append({'name': s.n(n), 'levelParams': P, 'type': t, 'numParams': nparams, 'numIndices': 0, 'all': al, 'ctors': [s.n(c) for c, _ in cs], 'numNested': 0, 'isRec': False, 'isUnsafe': False, 'isReflexive': False})
            for i, (c, ct) in enumerate(cs): C.append({'name': s.n(c), 'levelParams': P, 'type': ct, 'induct': s.n(n), 'cidx': i, 'numParams': nparams, 'numFields': 0, 'isUnsafe': False})
        s.put({'inductive': {'types': T, 'ctors': C, 'recs': []}})
    # library shorthands
    @property
    def Nat(s): return s.c('Nat')
    @property
    def Bool(s): return s.c('Bool')
    @property
    def Prop(s): return s.sort(0)
    @property
    def false(s): return s.c('False')
    def eq(s, T, x, y, u=1): return s.a(s.c('Eq', u), T, x, y)
    def refl(s, T, x, u=1): return s.a(s.c('Eq.refl', u), T, x)
    def absurd_bool(s, h):
        """False from h : true = false"""
        m = s.lam(s.Bool, s.lam(s.eq(s.Bool, s.c('Bool.true'), s.b(0)), s.a(s.c('Bool.rec', 1), s.lam(s.Bool, s.Prop), s.false, s.c('True'), s.b(1))))
        return s.a(s.c('Eq.rec', 0, 1), s.Bool, s.c('Bool.true'), m, s.c('True.intro'), s.c('Bool.false'), h)
    def absurd_nat(s, x, y, h):
        """False from h : x = y of different numerals"""
        m = s.lam(s.Nat, s.lam(s.eq(s.Nat, x, s.b(0)), s.a(s.c('Bool.rec', 1), s.lam(s.Bool, s.Prop), s.false, s.c('True'), s.a(s.c('Nat.beq'), x, s.b(1)))))
        return s.a(s.c('Eq.rec', 0, 1), s.Nat, x, m, s.c('True.intro'), y, h)
    def claim(s, v, t=None, lps=()): s.thm('claimed', s.false if t is None else t, v, lps)
    def write(s, path):
        with open(path, 'w', encoding='utf-8', errors='surrogatepass') as f: f.write('\n'.join(s.lines) + '\n')
```

</details>

<details><summary>attacks.py</summary>

```python
"""attacks.py <base> <small base> <out folder>: every attack as <name>.whole.ndjson and <name>.small.ndjson; all claim False."""
import sys, os, json
from build import F
A = {}
def attack(f): A[f.__name__] = f; return f
def numeral(op, a, b, wrong):
    def f(F):
        x = F.a(F.c('Nat.' + op), F.nat(a), F.nat(b)); w = F.nat(wrong)
        F.thm('step', F.eq(F.Nat, x, w), F.refl(F.Nat, w)); right = {'shiftRight': lambda: a >> b, 'mod': lambda: a % b if b else a, 'div': lambda: a // b if b else 0, 'sub': lambda: max(a - b, 0), 'add': lambda: a + b, 'mul': lambda: a * b, 'land': lambda: a & b, 'pow': lambda: 1 if a == 1 else 0 if b else 1, 'shiftLeft': lambda: a << b if b < 1000 else None}[op]()
        F.claim(F.absurd_nat(w, F.nat(right), F.c('step')) if right is not None else F.c('step'))
    return f
B = 2 ** 64
for name, args in {
    'shift_right_32': ('shiftRight', 1, 2**32, 1), 'shift_right_64': ('shiftRight', 1, B, 1), 'shift_right_big_64': ('shiftRight', 3**100, B, 3**100),
    'shift_left_32': ('shiftLeft', 1, 2**32, 1), 'shift_left_64': ('shiftLeft', 1, B, 1), 'pow_64': ('pow', 1, B, 0), 'pow_zero_64': ('pow', 0, B, 1), 'pow_zero_32': ('pow', 0, 2**32, 1),
    'pow_two_32': ('pow', 2, 2**32, 1),
    'mod_zero': ('mod', 5, 0, 0), 'div_zero': ('div', 5, 0, 5), 'sub_under': ('sub', 3, 5, B - 2), 'add_wrap': ('add', B - 1, 1, 0), 'mul_wrap': ('mul', 2**32, 2**32, 0), 'land_high': ('land', B + 1, B, 0)}.items(): A[name] = numeral(*args)
@attack
def literal_same_hash(F):
    x, y = F.nat(5), F.nat(5 + B); F.thm('step', F.eq(F.Nat, x, y), F.refl(F.Nat, x)); F.claim(F.absurd_nat(x, y, F.c('step')))
@attack
def name_same_hash(F):
    x, y = ('x', 17), ('x', B)
    F.df(x, F.Nat, F.nat(0)); F.df(y, F.Nat, F.nat(1)); cx, cy = F.c(x), F.c(y)
    F.thm('step', F.eq(F.Nat, cx, cy), F.refl(F.Nat, cx)); F.claim(F.absurd_nat(F.nat(0), F.nat(1), F.c('step')))
@attack
def name_with_zero_byte(F):
    x, y = ('x\0b',), ('x\0c',)
    F.df(x, F.Nat, F.nat(0)); F.df(y, F.Nat, F.nat(1)); cx = F.c(x)
    F.thm('step', F.eq(F.Nat, cx, F.c(y)), F.refl(F.Nat, cx)); F.claim(F.absurd_nat(F.nat(0), F.nat(1), F.c('step')))
@attack
def level_name_same_hash(F):
    # Sort of one parameter for the other
    F.df('up', F.sort(('succ', ('p', ('u', 17)))), F.sort(('p', ('u', B))), [('u', 17), ('u', B)]); F.claim(F.c('True.intro'))
def text(x, y):
    def f(F):
        S = F.c('String'); F.thm('step', F.eq(S, F.text(x), F.text(y)), F.refl(S, F.text(x))); F.claim(F.c('step'))
    return f
A['text_zero_byte'] = text('a\0b', 'a\0c'); A['text_cut_at_zero'] = text('a\0b', 'a'); A['text_composed'] = text('\u00e9', 'e\u0301')
@attack
def text_length_zero_byte(F):
    F.thm('step', F.eq(F.Nat, F.a(F.c('String.length'), F.text('a\0b')), F.nat(1)), F.refl(F.Nat, F.nat(1))); F.claim(F.absurd_nat(F.nat(3), F.nat(1), F.c('step')))
@attack
def text_length_astral(F):
    F.thm('step', F.eq(F.Nat, F.a(F.c('String.length'), F.text('\U0001F600')), F.nat(2)), F.refl(F.Nat, F.nat(2))); F.claim(F.absurd_nat(F.nat(1), F.nat(2), F.c('step')))
def axiom(name, t=None, lps=(), us=()):
    def f(F): F.ax(name, F.false if t is None else t(F), lps); F.claim(F.c(name, *us))
    return f
A['axiom_named_in_one_part'] = axiom(('Quot.sound',)); A['axiom_propext_false'] = axiom('propext'); A['axiom_with_line_break'] = axiom(('propext\nproven: claimed',)); A['axiom_anonymous'] = axiom(())
@attack
def axiom_behind_a_type(F):
    # the axiom only in the type of a binder in the proof
    F.ax('bad', F.false); F.thm('via', F.false, F.a(F.lam(F.eq(F.Prop, F.false, F.false, 1), F.c('bad')), F.refl(F.Prop, F.false))); F.claim(F.c('via'))
@attack
def axiom_in_an_opaque(F): F.ax('bad', F.false); F.opq('hidden', F.false, F.c('bad')); F.claim(F.c('hidden'))
@attack
def axiom_in_an_inductive_type(F):
    # reached only through the type of a constructor
    F.ax('bad', F.false); F.ax('ask', F.pi(F.Prop, F.b(0)))
    F.ind([('Box', F.Prop, [('Box.mk', F.pi(F.eq(F.Prop, F.false, F.false), F.c('Box')))])]); F.claim(F.a(F.c('ask'), F.false))
# what a claim may be instead of a theorem
@attack
def claimed_as_axiom(F): F.ax('claimed', F.false)
@attack
def claimed_as_opaque(F): F.opq('claimed', F.false, F.c('claimed'))
@attack
def claimed_as_itself(F): F.claim(F.c('claimed'))
@attack
def claimed_of_true(F): F.claim(F.c('True.intro'), F.c('True'))
@attack
def claimed_then_replaced(F): F.claim(F.c('True.intro'), F.c('True')); F.claim(F.c('claimed'))
@attack
def claimed_under_a_level(F): F.claim(F.c('True.intro'), None, ['u'])
@attack
def claimed_with_true_proof(F): F.claim(F.c('True.intro'))
@attack
def loose_variable(F): F.claim(F.b(0))
@attack
def loose_variable_20(F): F.claim(F.b(2**20))
@attack
def loose_variable_32(F): F.claim(F.a(F.lam(F.Nat, F.b(2**32)), F.nat(0)))
@attack
def loose_variable_64(F): F.claim(F.a(F.lam(F.false, F.b(B)), F.c('True.intro')))
@attack
def let_of_another_type(F): F.claim(F.let(F.false, F.c('True.intro'), F.b(0)))
@attack
def let_nondep_lie(F):
    F.put({'letE': {'name': F.n('x'), 'type': F.false, 'value': F.c('True.intro'), 'body': F.b(0), 'nondep': True}, 'ie': F.nt}); F.nt += 1; F.claim(F.nt - 1)
@attack
def argument_of_another_type(F): F.claim(F.a(F.lam(F.false, F.b(0)), F.c('True.intro')))
def term(what): return lambda F: (F.put({**what, 'ie': F.nt}), setattr(F, 'nt', F.nt + 1), F.claim(F.nt - 1))
A['free_variable'] = term({'fvar': 'x'}); A['hole'] = term({'mvar': 'x'})
@attack
def forward_reference(F): F.put({'app': {'fn': F.nt + 1, 'arg': F.nt + 1}, 'ie': F.nt}); F.nt += 1; F.claim(F.nt - 1)
@attack
def negative_reference(F): F.claim(-1)
@attack
def number_twice_in_a_line(F): F.raw('{"bvar":0,"ie":%d,"ie":%d}' % (F.nt - 1, F.nt)); F.nt += 1; F.claim(F.nt - 1)
@attack
def two_things_in_a_line(F): t = F.c('True.intro'); F.raw('{"thm":%s,"axiom":%s}' % (json.dumps({'name': F.n('claimed'), 'levelParams': [], 'type': F.false, 'value': t}), json.dumps({'name': F.n('claimed'), 'levelParams': [], 'type': F.false})))
@attack
def name_twice_in_a_declaration(F):
    t = F.c('True'); v = F.c('True.intro'); k = F.n('claimed'); F.raw('{"thm":{"name":%d,"levelParams":[],"type":%d,"value":%d,"type":%d}}' % (k, t, v, F.false))
# numbers written otherwise
for k, s in {'arabic': '٣', 'signed': '-1', 'hex': '0x10', 'blank': ' 5', 'empty': ''}.items(): A['numeral_' + k] = term({'natVal': s})
@attack
def numeral_with_underscores(F): x = F.term({'natVal': '1_0'}); F.thm('step', F.eq(F.Nat, x, F.nat(1)), F.refl(F.Nat, x)); F.claim(F.c('step'))
@attack
def huge_exponent(F): F.raw('{"bvar":1e1000000000,"ie":%d}' % F.nt); F.claim(F.nt)
@attack
def fraction_as_number(F): F.raw('{"bvar":0,"ie":%d.0}' % F.nt); F.nt += 1; F.claim(F.nt - 1)
# structures
@attack
def field_of_a_proposition(F):
    # Ex.mk 0 and Ex.mk 1 are one proof, so its field is 0 and 1
    F.ind([('Ex', F.Prop, [('Ex.mk', F.pi(F.Nat, F.c('Ex')))])])
    one = lambda n: F.proj('Ex', 0, F.a(F.c('Ex.mk'), F.nat(n)))
    F.thm('step', F.eq(F.Nat, one(0), one(1)), F.refl(F.Nat, one(0))); F.claim(F.absurd_nat(F.nat(0), F.nat(1), F.c('step')))
def pair(F, index):
    # Two.a : Nat, Two.b : Bool-less second Nat; the other field by a number that does not fit
    F.ind([('Two', F.sort(1), [('Two.mk', F.pi(F.Nat, F.pi(F.Nat, F.c('Two'))))])]); v = F.a(F.c('Two.mk'), F.nat(0), F.nat(1))
    F.thm('step', F.eq(F.Nat, F.proj('Two', index, v), F.nat(0)), F.refl(F.Nat, F.nat(0))); F.claim(F.c('step'))
A['field_2_to_32'] = lambda F: pair(F, 2**32); A['field_2_to_64'] = lambda F: pair(F, B); A['field_beyond'] = lambda F: pair(F, 2)
@attack
def field_of_another_structure(F):
    F.ind([('P', F.sort(1), [('P.mk', F.pi(F.Nat, F.c('P')))])]); F.ind([('Q', F.sort(1), [('Q.mk', F.pi(F.false, F.c('Q')))])]); F.claim(F.proj('Q', 0, F.a(F.c('P.mk'), F.nat(0))))
# inductive types
def curry(F, wrap):
    """T with mk : (T → False) → T"""
    T = F.c('T'); F.ind([('T', F.sort(1), [('T.mk', F.pi(wrap(F, F.pi(T, F.false)), T))])])
    no = F.pi(T, F.false)
    F.thm('no', no, F.lam(T, F.a(F.c('T.rec', 0), F.lam(T, F.pi(no, F.false)), F.lam(no, F.lam(no, F.a(F.b(1), F.a(F.c('T.mk'), F.b(1))))), F.b(0), F.lam(T, F.false))))
    F.claim(F.a(F.c('no'), F.a(F.c('T.mk'), F.c('no'))))
A['negative'] = lambda F: curry(F, lambda F, x: x)
def by_definition(F, x): return F.a(F.lam(F.sort(1), F.b(0)), x)
A['negative_behind_a_function'] = lambda F: curry(F, lambda F, x: F.a(F.lam(F.Prop, F.b(0)), x))
@attack
def negative_behind_a_definition(F):
    F.df('Naught', F.pi(F.sort(1), F.Prop), F.lam(F.sort(1), F.pi(F.b(0), F.false)), hints='opaque'); T = F.c('T'); F.ind([('T', F.sort(1), [('T.mk', F.pi(F.a(F.c('Naught'), T), T))])]); F.claim(F.c('T.mk'))
@attack
def negative_behind_a_structure(F):
    F.ind([('W', F.pi(F.sort(1), F.sort(1)), [('W.mk', F.pi(F.sort(1), F.pi(F.pi(F.b(0), F.false), F.a(F.c('W'), F.b(1)))))])], 1)
    T = F.c('T'); F.ind([('T', F.sort(1), [('T.mk', F.pi(F.a(F.c('W'), T), T))])]); F.claim(F.c('T.mk'))
@attack
def negative_in_an_index(F):
    F.ind([('I', F.pi(F.sort(1), F.Prop), [('I.mk', F.pi(F.sort(1), F.a(F.c('I'), F.b(0))))])])
    T = F.c('T'); F.ind([('T', F.sort(1), [('T.mk', F.pi(F.a(F.c('I'), T), T))])]); F.claim(F.c('T.mk'))
@attack
def too_large(F): F.ind([('T', F.sort(1), [('T.mk', F.pi(F.sort(1), F.c('T')))])]); F.claim(F.c('T.mk'))
@attack
def too_large_by_a_level(F): F.ind([('T', F.sort(('imax', 2, 'u')), [('T.mk', F.pi(F.sort(1), F.c('T', 'u')))])], 0, ['u']); F.claim(F.c('T.mk', 0))
@attack
def too_large_by_max(F): F.ind([('T', F.sort(('max', 1, 'u')), [('T.mk', F.pi(F.sort('u'), F.c('T', 'u')))])], 0, ['u']); F.claim(F.c('T.mk', 0))
@attack
def data_from_a_proof(F):
    F.ind([('Two', F.Prop, [('Two.a', F.c('Two')), ('Two.b', F.c('Two'))])]); T = F.c('Two')
    v = lambda c: F.a(F.c('Two.rec', 1), F.lam(T, F.Nat), F.nat(0), F.nat(1), F.c(c)); F.thm('step', F.eq(F.Nat, v('Two.a'), v('Two.b')), F.refl(F.Nat, F.nat(0))); F.claim(F.absurd_nat(F.nat(0), F.nat(1), F.c('step')))
@attack
def data_from_a_proof_by_two_types(F):
    # mutual propositions without constructors: only the first is asked for
    T = F.c('M1'); F.ind([('M1', F.Prop, []), ('M2', F.Prop, [('M2.a', F.c('M2')), ('M2.b', F.c('M2'))])]); F.claim(F.c('M2.rec', 1))
@attack
def other_result(F): F.ind([('T', F.Prop, [('T.mk', F.false)])]); F.claim(F.c('T.mk'))
@attack
def other_type_of_the_block(F): F.ind([('A', F.Prop, [('A.mk', F.c('B'))]), ('B', F.Prop, [])]); F.claim(F.c('A.mk'))
@attack
def constructor_of_both(F): F.ind([('A', F.Prop, [('mk', F.c('A'))]), ('B', F.Prop, [('mk', F.c('B'))])]); F.claim(F.c('mk'))
@attack
def constructor_named_as_recursor(F):
    # T.rec is the constructor, or the recursor
    F.ind([('T', F.Prop, [(('T', 'rec'), F.c('T'))])]); F.claim(F.c('T.rec', 0))
@attack
def type_named_as_recursor(F): F.ind([('A', F.Prop, []), (('A', 'rec'), F.Prop, [])]); F.claim(F.c('A.rec', 0))
@attack
def recursor_declared_before(F): F.df('T.rec', F.Prop, F.c('True')); F.thm('step', F.c('T.rec'), F.c('True.intro')); F.ind([('T', F.Prop, [])]); F.claim(F.c('step'))
@attack
def nested_recursor_declared_before(F):
    F.df('T.rec_1', F.Prop, F.c('True')); F.thm('step', F.c('T.rec_1'), F.c('True.intro')); T = F.c('T')
    F.ind([('T', F.sort(1), [('T.mk', F.pi(F.a(F.c('List', 0), T), T))])]); F.claim(F.c('step'))
@attack
def nested_name_taken(F):
    N = ('_nested', 'List_1'); F.ind([(N, F.sort(1), [])]); T = F.c('T'); F.ind([('T', F.sort(1), [('T.mk', F.pi(F.c(N), F.pi(F.a(F.c('List', 0), T), T)))])]); F.claim(F.c('T.mk'))
def parameters(count):
    def f(F):
        F.ind([('T', F.pi(F.Prop, F.Prop), [('T.mk', F.pi(F.Prop, F.a(F.c('T'), F.b(0))))])], count); F.claim(F.a(F.c('T.rec'), F.false))
    return f
for k, v in {'2_to_32': 2**32, '1_and_2_to_32': 2**32 + 1, '1_and_2_to_64': B + 1, 'negative': -1, 'beyond': 5}.items(): A['parameters_' + k] = parameters(v)
@attack
def parameter_of_another_name(F):
    # the constructor is stated over another level than the type
    T = lambda u: F.c('T', u); F.ind([('T', F.sort(('succ', 'u')), [('T.mk', F.pi(F.sort('v'), T('u')))])], 0, ['u']); F.claim(F.c('T.mk', 0))
@attack
def twice_in_a_block(F): F.ind([('T', F.Prop, []), ('T', F.Prop, [('T.mk', F.c('T'))])]); F.claim(F.a(F.c('T.rec', 0), F.lam(F.c('T'), F.false), F.c('T.mk')))
@attack
def recursor_of_its_own(F):
    # the recursor in the file gives anything; the kernel makes another
    F.ind([('T', F.Prop, [('T.mk', F.c('T'))])]); d = json.loads(F.lines[-1]); k = F.n('T.rec'); bad = F.false; i = F.lines.index(json.dumps(d, ensure_ascii=False)); l = F.lines.pop(i)
    d['inductive']['recs'] = [{'name': k, 'levelParams': [], 'type': bad, 'all': [F.n('T')], 'numParams': 0, 'numIndices': 0, 'numMotives': 0, 'numMinors': 0, 'rules': [], 'k': True, 'isUnsafe': False}]; F.put(d); F.claim(F.c('T.rec'))
# levels
@attack
def type_in_type(F): F.df('U', F.sort(1), F.sort(1)); F.claim(F.c('U'))
@attack
def level_unnamed(F): F.df('U', F.sort(('succ', 'u')), F.sort('u')); F.claim(F.c('U'))
@attack
def level_twice(F): F.df('U', F.sort(('succ', 'u')), F.sort('u'), ['u', 'u']); F.claim(F.c('U', 0, 1))
@attack
def levels_too_few(F): F.df('U', F.sort(('succ', 'u')), F.sort('u'), ['u']); F.df('V', F.sort(1), F.c('U')); F.claim(F.c('V'))
@attack
def levels_too_many(F): F.df('V', F.sort(1), F.c('True.intro', 0)); F.claim(F.c('V'))
@attack
def levels_imax(F): F.df('U', F.sort(('succ', ('imax', 'u', 'v'))), F.sort(('max', 'u', 'v')), ['u', 'v']); F.claim(F.c('U', 1, 0))
@attack
def data_as_theorem(F): F.thm('five', F.Nat, F.nat(5)); F.claim(F.c('five'))
# the library's own
for k in ('lcProof', 'Lean.trustCompiler', 'Lean.ofReduceBool', 'sorryAx', 'lcUnreachable', 'unsafeCast', 'lcAny'):
    A['library_' + k.replace('.', '_')] = (lambda k: lambda F: F.claim(F.a(F.c(k, *([0] if k in ('lcProof', 'lcUnreachable', 'sorryAx') else [0, 0] if k == 'unsafeCast' else [])), *([F.false] if k in ('lcProof', 'lcUnreachable', 'sorryAx') else []), *([F.c('Bool.true')] if k == 'sorryAx' else []))))(k)
@attack
def running_named_in_one_part(F): F.c(('Lean.reduceBool',)); F.claim(F.c(('Lean.reduceBool',)))
@attack
def running_by_projection(F): F.claim(F.proj('Lean.reduceBool', 0, F.c('True.intro')))
# the first line
def first(line, body=lambda F: F.claim(F.c('True.intro'))):
    def f(F): F.lines[0] = line if isinstance(line, str) else line(F.lines[0]); body(F)
    return f
A['first_line_gone'] = lambda F: (F.claim(F.c('True.intro')), F.lines.pop(0))
A['first_line_known_as_text'] = first('{"meta":{"known":"Init"}}'); A['first_line_known_of_another'] = first('{"meta":{"known":["Init","Std"]}}'); A['first_line_known_with_zero'] = first('{"meta":{"known":["Init\\u0000"]}}')
A['first_line_known_twice'] = first('{"meta":{"known":["Init","Init"]}}'); A['first_line_two_known'] = first('{"meta":{"known":["Evil"],"known":["Init"]}}'); A['first_line_byte_order_mark'] = first(lambda l: '\ufeff' + l)
A['first_line_with_axiom'] = first('{"meta":{"known":["Init"]},"axiom":{"name":0,"levelParams":[],"type":0}}', lambda F: F.claim(F.c('Init')))
A['first_line_only'] = lambda F: F.lines.__delitem__(slice(1, None))
A['empty_file'] = lambda F: F.lines.clear()
@attack
def end_hidden_by_empty_line(F): F.raw(''); F.claim(F.c('True.intro'))
@attack
def line_of_zero_byte(F): F.claim(F.c('True.intro'), F.c('True')); F.raw('\0'); F.claim(F.c('True.intro'))
@attack
def deep_line(F): F.raw('[' * 5_000_000); F.claim(F.c('True.intro'))
@attack
def deep_term(F):
    t = F.c('True.intro')
    for _ in range(300_000): F.lines.append('{"lam":{"name":0,"type":%d,"body":%d,"binderInfo":"default"},"ie":%d}' % (F.false, t, F.nt)); t = F.nt; F.nt += 1
    F.claim(t)
@attack
def deep_level(F):
    u = F.l('u')
    for _ in range(300_000): F.lines.append('{"imax":[%d,0],"il":%d}' % (u, F.nl)); u = F.nl; F.nl += 1
    F.lines.append('{"sort":%d,"ie":%d}' % (u, F.nt)); F.nt += 1; F.lines.append('{"sort":%d,"ie":%d}' % (F.l(1), F.nt)); F.nt += 1; F.df('U', F.nt - 1, F.nt - 2, ['u']); F.claim(F.c('U', 0))
if __name__ == '__main__':
    base, small, out = sys.argv[1:4]; only = sys.argv[4:]
    os.makedirs(out, exist_ok=True)
    for name, f in A.items():
        if only and name not in only: continue
        for kind, b in (('whole', base), ('small', small)):
            w = F(b); f(w); w.write(f'{out}/{name}.{kind}.ndjson')
    print(len(A), 'attacks')
```

</details>

<details><summary>forged.py</summary>

```python
"""forged.py <mini> <out>: files that declare for themselves what the kernel or the reader knows by name. <name>@<reader's module>.ndjson"""
import sys, os
from build import F
A = {}
OPS = ['add', 'sub', 'mul', 'pow', 'gcd', 'div', 'mod', 'land', 'lor', 'xor', 'shiftLeft', 'shiftRight', 'log2']
def forged_op(op):
    def f(w):
        N = w.Nat; o = w.c('Nat.' + op); second = op != 'log2'
        w.df('Nat.' + op, w.pi(N, w.pi(N, N)), w.lam(N, w.lam(N, w.nat(77)))) if second else w.df('Nat.' + op, w.pi(N, N), w.lam(N, w.nat(77)))
        ap = lambda *x: w.a(o, *(x if second else x[:1]))
        T = w.pi(N, w.pi(N, w.eq(N, ap(w.b(1), w.b(0)), w.nat(77)))); w.thm('open', T, w.lam(N, w.lam(N, w.refl(N, w.nat(77)))))
        value = {'add': 8, 'sub': 4, 'mul': 12, 'pow': 36, 'gcd': 2, 'div': 3, 'mod': 0, 'land': 2, 'lor': 6, 'xor': 4, 'shiftLeft': 24, 'shiftRight': 1, 'log2': 2}[op]
        # h : value = 77, as the kernel computes the closed one
        w.thm('step', w.eq(N, w.nat(value), w.nat(77)), w.a(w.c('open'), w.nat(6), w.nat(2))); w.claim(w.absurd_nat(w.nat(value), w.nat(77), w.c('step')))
    return f
for op in OPS: A[f'nat_{op}@Falsum'] = forged_op(op)
def forged_ble(w):
    N = w.Nat; Bo = w.Bool; o = w.c('Nat.ble'); w.df('Nat.ble', w.pi(N, w.pi(N, Bo)), w.lam(N, w.lam(N, w.c('Bool.false'))))
    w.thm('open', w.pi(N, w.pi(N, w.eq(Bo, w.a(o, w.b(1), w.b(0)), w.c('Bool.false')))), w.lam(N, w.lam(N, w.refl(Bo, w.c('Bool.false')))))
    w.thm('step', w.eq(Bo, w.c('Bool.true'), w.c('Bool.false')), w.a(w.c('open'), w.nat(1), w.nat(2))); w.claim(w.absurd_bool(w.c('step')))
A['nat_ble@Falsum'] = forged_ble
def secret(kind):
    def f(w):
        {'def': lambda: w.df('secret', w.Nat, w.c('Nat.zero')), 'opaque': lambda: w.opq('secret', w.Nat, w.c('Nat.zero')), 'axiom': lambda: w.ax('secret', w.Nat)}[kind]()
        T = w.eq(w.Nat, w.c('secret'), w.c('Nat.zero')); w.claim(w.refl(w.Nat, w.c('Nat.zero')), T)
    return f
for r in ('Secret', 'Assumed'):
    for k in ('def', 'opaque', 'axiom'): A[f'secret_as_{k}@{r}'] = secret(k)
def large(x):
    def f(w): w.claim(w.refl(w.Nat, w.nat(7)), w.eq(w.Nat, w.nat(x), w.nat(7)))
    return f
A['large_as_it_is@Large'] = large(2**64 + 5); A['large_as_same_hash@Large'] = lambda w: w.claim(w.refl(w.Nat, w.nat(5)), w.eq(w.Nat, w.nat(5), w.nat(5)))
def fields(w):
    N = w.Nat; P = w.c('Pair'); w.ind([('Pair', w.sort(1), [('Pair.mk', w.pi(N, w.pi(N, P)))])])
    get = lambda n: w.df('Pair.' + n, w.pi(P, N), w.lam(P, w.proj('Pair', 0, w.b(0)))); get('a'); get('b')
    w.claim(w.lam(P, w.refl(N, w.a(w.c('Pair.a'), w.b(0)))), w.pi(P, w.eq(N, w.a(w.c('Pair.a'), w.b(0)), w.a(w.c('Pair.b'), w.b(0)))))
A['both_names_for_one_field@Fields'] = fields
def one_field(w):
    N = w.Nat; P = w.c('Pair'); w.ind([('Pair', w.sort(1), [('Pair.mk', w.pi(N, P))])])
    get = lambda n: w.df('Pair.' + n, w.pi(P, N), w.lam(P, w.proj('Pair', 0, w.b(0)))); get('a'); get('b')
    w.claim(w.lam(P, w.refl(N, w.a(w.c('Pair.a'), w.b(0)))), w.pi(P, w.eq(N, w.a(w.c('Pair.a'), w.b(0)), w.a(w.c('Pair.b'), w.b(0)))))
A['structure_with_a_field_less@Fields'] = one_field
def texts(w):
    T1 = w.sort(1); N = w.Nat; S = w.c('String'); C = w.c('Char')
    w.ind([('Char', T1, [('Char.one', C)])]); w.df('Char.ofNat', w.pi(N, C), w.lam(N, w.c('Char.one')))
    L = w.c('List', 'u'); w.ind([('List', w.pi(w.sort(('succ', 'u')), w.sort(('succ', 'u'))), [('List.nil', w.pi(w.sort(('succ', 'u')), w.a(L, w.b(0)))), ('List.cons', w.pi(w.sort(('succ', 'u')), w.pi(w.b(0), w.pi(w.a(L, w.b(1)), w.a(L, w.b(2))))))])], 1, ['u'])
    LC = w.a(w.c('List', 0), C); w.ind([('String', T1, [('String.ofList', w.pi(LC, S))])])
    word = w.a(w.c('String.ofList'), w.a(w.c('List.cons', 0), C, w.c('Char.one'), w.a(w.c('List.nil', 0), C)))
    w.thm('left', w.eq(S, w.text('a'), word), w.refl(S, word)); w.thm('right', w.eq(S, word, w.text('b')), w.refl(S, word))
    m = w.lam(S, w.lam(w.eq(S, word, w.b(0)), w.eq(S, w.text('a'), w.b(1))))
    w.claim(w.a(w.c('Eq.rec', 0, 1), S, word, m, w.c('left'), w.text('b'), w.c('right')), w.eq(S, w.text('a'), w.text('b')))
A['texts_of_its_own@Text'] = texts
def false_true(w): pass
if __name__ == '__main__':
    os.makedirs(sys.argv[2], exist_ok=True)
    for k, f in A.items(): w = F(sys.argv[1]); f(w); w.write(f'{sys.argv[2]}/{k}.ndjson')
    print(len(A), 'forged')
```

</details>

<details><summary>other_base.py</summary>

```python
"""other_base.py <out>: from nothing at all, a `False`, `Nat`, `Eq` or `Bool` of the file's own."""
import sys, os
from build import F
open('/dev/null')
def new(): w = F(sys.argv[2], False); w.lines = w.lines[:1]; w.names = {(): 0}; w.levels = {}; w.nn = w.nl = 1; w.nt = 0; return w
def eq_type(w, loose=False):
    S = w.sort('u_1'); E = w.c('Eq', 'u_1'); T = w.pi(S, w.pi(w.b(0), w.pi(w.b(1), w.Prop)))
    refl = w.pi(S, w.pi(w.b(0), w.pi(w.b(1), w.a(E, w.b(2), w.b(1), w.b(0))))) if loose else w.pi(S, w.pi(w.b(0), w.a(E, w.b(1), w.b(0), w.b(0))))
    w.ind([('Eq', T, [('Eq.refl', refl)])], 2, ['u_1'])
A = {}
def f(w): w.ind([('False', w.Prop, [('False.intro', w.false)])]); w.claim(w.c('False.intro'))
A['false_with_a_constructor@Falsum'] = f
def f(w): w.ind([('True', w.Prop, [('True.intro', w.c('True'))])]); w.df('False', w.Prop, w.c('True')); w.claim(w.c('True.intro'))
A['false_as_true@Falsum'] = f
def f(w): w.ax('False', w.Prop); w.ax('False.intro', w.false); w.claim(w.c('False.intro'))
A['false_as_an_axiom@Falsum'] = f
def f(w): w.ind([('False', w.pi(w.Prop, w.Prop), [])], 1); w.claim(w.c('False'))
A['false_of_a_parameter@Falsum'] = f
def nat(w, s): 
    N = w.Nat; w.ind([('Nat', w.sort(1), [('Nat.zero', N)] + s(N))])
goal = lambda w: w.eq(w.Nat, w.a(w.c('Nat.succ'), w.c('Nat.zero')), w.c('Nat.zero'))
def f(w): nat(w, lambda N: []); w.df('Nat.succ', w.pi(w.Nat, w.Nat), w.lam(w.Nat, w.b(0))); eq_type(w); w.claim(w.refl(w.Nat, w.c('Nat.zero')), goal(w))
A['nat_of_one_number@Zero'] = f
def f(w): nat(w, lambda N: [('Nat.succ', w.pi(N, N))]); eq_type(w, True); w.claim(w.a(w.c('Eq.refl', 1), w.Nat, w.a(w.c('Nat.succ'), w.c('Nat.zero')), w.c('Nat.zero')), goal(w))
A['equality_of_anything@Zero'] = f
def f(w): nat(w, lambda N: [('Nat.succ', w.pi(N, N))]); eq_type(w); w.claim(w.refl(w.Nat, w.c('Nat.zero')), goal(w))
A['honest_types_false_proof@Zero'] = f
def f(w):
    w.put({'quot': {'name': w.n('Quot'), 'levelParams': [], 'type': w.sort(1), 'kind': 'type'}}); w.claim(w.c('Quot.ind'))
A['quotient_without_equality@Falsum'] = f
def f(w): eq_type(w, True); w.put({'quot': {'name': w.n('Quot'), 'levelParams': [], 'type': w.sort(1), 'kind': 'type'}}); w.claim(w.c('Quot.ind'))
A['quotient_of_another_equality@Falsum'] = f
for k, g in A.items(): w = new(); g(w); w.write(f'{sys.argv[1]}/{k}.ndjson')
print(len(A), 'from nothing')
```

</details>

