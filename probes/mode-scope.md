# Typing-mode diagnostics  

[mode-scope.sh](mode-scope.sh) preserves three outcome probes and runs against its own checkout. From that checkout's root:  

```bash
PATH="/opt/homebrew/bin:$PATH" scripts/job-slot.sh bash probes/mode-scope.sh
```

On source tree `6b104bb87`, nested predicates produce `4` and `0`, and nested narrowing produces `5` and `0`, as expected. Conditional overload selection produces `plain` three times, while the probe asks for `bounded`, `plain`, `plain`. The script exits 1 and preserves that discrepancy; it does not silently change the expected output to match the compiler.  

These are diagnostic expectations, not an independent language specification. In particular, the overload expectation needs review against the language's dispatch rules before becoming a permanent outcome test or motivating a compiler change. Generated compiler artifacts and logs belong in `data/` and the shared build store.  
