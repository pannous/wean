# Imported proof provenance diagnostic  

These are diagnostic programs, not public samples or tests asserting a refusal.  
`library.wap` supplies one explicit-axiom theorem and one reflexive theorem.  
`source-consumer.wap` reads the source. `consumer.wap` reads the generated module  
and exercises the qualified spelling of the imported law.  

Run the matching verifier with `--again --built` pointing to  
`../../data/provenance/library.wasm`, and `library.wap` as its input. Run the  
source and compiled consumers with the same verifier and companion sources.  
The verifier's `--built` and input paths are relative to the invocation directory;  
the consumers' `use` paths are relative to their source files.  

`../installed-provenance/` preserves the earlier installed-verifier input, with  
unqualified imported names and producer-side `axioms of` questions. Its consumer  
reads `../../data/installed-provenance/library.wasm`; create that output directory  
and build its library with the installed verifier's `--built` option there.  
Previously generated wasm and certificate files stay in their original data  
directories. This diagnostic is  
not a claim that the current verifier reproduces the installed verifier's output.  
