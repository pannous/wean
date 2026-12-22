# wap-t4e-port handover (reboot)

- Worktree: /Volumes/Worktrees/proof-cache-measure, branch s7-nat-narrowing, tip 83c17cde2 (pushed as wip-s7-nat-narrowing)
- Card #255 (nat narrowing promise). Two real commits on main de62d338a:
  - ccff731bd narrowed_call terms its call (dispatch.wap); a choice of narrowings termed at its arms (fits.wap converted Narrowed tails); a proof's wait at a function's close goes to at_entry, not s.late (terms.wap pending_resumed)
  - 032e86845 termed keeps no term when its read waited (`not s.waiting`); inverse_at reads the inverse's value anew under its condition's premise (answered_read)
  - 83c17cde2 = WIP site prints (SITE rejected / SITE by_effect in terms.wap term_of / by_effect): DROP before handoff (git reset --hard 032e86845)
- Results on base 9c7a3c511: probes data/s7/nat/{pred,let,onepart,blocks}.wap all Proved (no "rests on text"); areas theory_verify theory_statements laws_page theory_measures_wanted theory_recursors_wanted theory_elaborate 172 ✓, no new reds.
- Meters on de62d338a: tip walked 0, rejected 19, empty roots 4, by effect 7; main walked 0, rejected 3, empty roots 4, by effect 2. Rise unexplained.
- Interrupted: the site capture `python3 data/s7/meter-sites.py HEAD /Volumes/Worktrees/proof-cache-measure/data/logs/t4e-port/sites-tip.log` (vitals' compile with the WIP prints, output kept), stopped for the reboot. Rerun it, then `grep ^SITE` the log.
- Next: rerun the site capture; fix or explain the rejected/by-effect rise; drop the WIP commit; re-gate (hello, probes, areas, vitals --walked HEAD vs origin/main); send the shape and sites to wap-supervisor for OK; then hand off and tell wap-fable-match it landed.
- Waiting on others: none. Supervisor carded the list(nat) finding separately (#264). Card fn-words-opaque-rule gained fable-match's GLOBAL_NAME site.
