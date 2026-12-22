
## test_check:8 (an if's condition spares the check)  
- Solved half: the condition reaches the kernel (instance_entered enters a done function under holds_only), and the lost  
  DEFINER fact was effects_joined reading a function whose body was still being typed (its define is held early for its  
  hypotheses): effects now join only functions typed to their end (effects.wap is_joinable).  
- Open half: the condition reads as a statement, but no subtype `int where it > 0` exists yet when the if is typed:  
  declared_read leaves a signature's subtype unread, so f's subtype is made only when f is first typed, at the call in  
  the then-arm, after the if's finding. Fix lies with the subtypes' reading (one-elaborator lane B): read a program's  
  written subtypes before its statements are typed, or prove the call's obligation from the if's fact.  
- data/sk/w0.sh <other tree> <probes…> builds that tree's wap0 with this tree's tools and runs probes with it (~8 min).  

- Typing swallows raises: readings_typed (wap/core/analyze/calls.wap reading_typed) wraps typed_form in try/catch, so a raise anywhere inside typing drops that reading and another is tried. A debug raise there never shows; a real raise from a side read (a term, locals) silently changes how a node is typed. Side reads at typing catch their own errors (types.wap with_term_read).  

- Self-compile at 49c795e13 measured 8053G instructions (507 s) with --heap-mb 3072, against 778.9G (61 s) at 701cf927d; peak footprint 3.51G in both, at the heap cap; hello unchanged (2.68G). Heap thrash or a real regression: not told apart (performance work paused).  

- Cyclic records spin ==: Entering holds s: TypingState, which holds every TypedFunction, so a TypedFunction field holding an Entering made a structural == (any_equal) walk the cycle forever (wap0 ran past its cap compiling types/types.wap). A record that reaches TypingState is never stored in a fact or compared with ==; state keyed by instance_key lives in TypingState (body_gammas, enclosing_of). Finding such a spin: the backtrace repeats unnamed (T, T) -> i32 functions under any_equal; build wap0 (data/probe/gamma/wap0.sh) and read its name section.  

- git grep on this Mac takes POSIX ERE: `git grep -E "\bNAME\b"` matches nothing, so a leftover-name check passes falsely after a rename. Check with `grep -rnE "\bNAME\b" wap lib` or `git grep -w NAME`.  
