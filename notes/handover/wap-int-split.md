# wap-int-split handover

- Worktree: /Volumes/Worktrees/audit, branch s7-body-headed, tip 5311f8629 (pushed as wip-s7-body-headed; not handed off)
- Task: core_place fix (the user's decision, relayed by the supervisor): a function body containing a return is headed by
  the function's written result.
  - c81633782 fix: in terms.wap, is_body is shared and value_headed gives a body its function's result (+3 net lines)
  - 5311f8629 test: an outcome line appended to test/wap/test_theory_values.wap (`?? return ø` over an `int?` function;
    both arms Proved; main refuses both)

## Measured
- sites (data/probe/a25/sites/bh1.rejected): rejected 2. type_notation.wap:127:35 is gone. The two rejected now are
  primitives.wap:137:68 (HELPERS[name]) and lists.wap:27:62 (TYPED_HELPERS[operation]); fable-match is probing these
  under #262. It is unknown whether main has them too.
- Siblings (data/probe/a25/sites/hc1.headed): 29 bodies change heading. None narrows:
  - T → T?: e.g. environment.wap:251, wasm.wap:181, type_notation.wap:127
  - ø → T?
  - X → nothing, where the result has no kernel term: bare `as list`, no result, lambda bodies (tokens.wap:17/35/47/95,
    lines.wap:20, operator_table.wap:248, host.wap:108, recursion.wap:239, flow.wap:69, calls.wap:698/843). These may
    lose terms. If walked regresses, fall back to the value heading when the result gives none.

## Interrupted by the reboot (rerun)
1. `bash data/probe/a25/rejected_sites.sh b21e4ca13 main1`: main baseline, to tell whether the 2 HELPERS sites are new
2. `python3 scripts/vitals.py --walked HEAD` on s7-body-headed: walked must be ≤ main (0)

## Next
- Rerun both runs.
- Run areas: `bash test/wap/run.sh --wait` with the theory areas + rules + functions_calls; no new reds allowed.
- Report to the supervisor (bar: 127 gone ✓, rejected ≤ main−1, walked ≤ main, no new reds).
- Land after s7-globals-named-node, handing off to wap-integrator-2.
- Cleanup: the local wip branches s7-loop-binder and s7-uncalled-lambda can be deleted.
- This file is uncommitted; delete it once it has been read.
