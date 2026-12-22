# Soundness diagnostics  

These files preserve candidate Wap proofs and their limitations. They are diagnostic inputs, not an accepted proof library or tests that require the compiler to refuse a valid proof. The independently checked conditional schemas are in [soundness.lean](../../wap/proofs/soundness.lean), with their assumptions explained in [the dossier](../../wap/proofs/soundness.md).  

| Input | Observed outcome |  
|---|---|  
| [existing.wap](existing.wap) | Exit 1: the identity law's lambda proof is refused. The desired behavior is also covered by `test/wap/test_theory_verify.wap`. |  
| [basics.wap](basics.wap) | Exit 1: evidence and implication proof terms are refused; `add_zero` is undefined. `false_excluded` alone is reported `Proved`: its conclusion is conditional on an explicit argument of type `False`. It does not derive `False` without a hypothesis. |  
| [derived.wap](derived.wap) | Exit 1: proof-term, function-arity and result-type refusals. None of these candidates establishes its intended schema in Wap. |  
| [automatic.wap](automatic.wap) | Exit 1: implication identity is `Untested`; the other three laws are reported as left out by typing. No accepted proof is established. |  

The verifier prints empty `axioms of` lists for several refused or untested declarations. Those lists do not establish that the declarations were proved; read the verdict and exit status as well.  

The recorded run uses tree `6b104bb87` and the companion verifier built from source `48cb32d41` at `/Volumes/Worktrees/Build/wap-store/wap1-bf03cf4c7502e23e/bin/wap-seed/verify.wasm`, run by its sibling native binary. This identifies the checked artifacts; it is not a claim about every later compiler build. Run one input from the checkout root with:  

```bash
PATH="/opt/homebrew/bin:$PATH" scripts/job-slot.sh \
  /Volumes/Worktrees/Build/wap-store/wap1-bf03cf4c7502e23e/bin/wap \
  /Volumes/Worktrees/Build/wap-store/wap1-bf03cf4c7502e23e/bin/wap-seed/verify.wasm \
  --tree "$PWD" --again probes/soundness/existing.wap
```

Substitute another input from the table to inspect its outcome. The command uses an existing local build artifact; on another machine supply the native binary and companion verifier from the same compiler build. Output logs belong in `data/proof-probes/`. Certificate writing is not enabled for these diagnostic runs.  

The independent checked supplement runs with `bash test/wap/test_soundness.sh` and requires Lean. Its five conditional schemas pass with empty logical-axiom reports; their explicit premises still apply.  
