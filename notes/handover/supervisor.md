# Supervisor handover (reboot, 2026-12-15 afternoon)

Read this first after the reboot, then each session's notes/handover/<session>.md.

## Restart
Resume each session in its own tmux session with ~/dev/bin/claude-remote.sh (same name), resuming its Claude id:
`claude --name <name> --remote-control <name> --permission-mode bypassPermissions --effort medium --resume <id>`
Prompt for each: "RESUME after a reboot. You are <name> again. Read notes/handover/<name>.md, check your worktrees
with git status --short -uall, rerun what was interrupted (heavy runs in scripts/job-slot.sh), then carry on;
report to wap-supervisor only for landed, blocked or a decision."

| session | Claude id | handover | state |
|---|---|---|---|
| wap-supervisor | 6da45e55-38e1-4a6b-bdb0-6dea8553060d | this file | rounds (crons die with the session: re-create integration + vitals rounds) |
| wap-integrator | 40284324-0337-4013-8c55-dc6cc9b00cde | wap-integrator.md | integ-remerge at 23f15abd7, clean, queue empty |
| wap-integrator-2 | 6544e2df-c56e-4ece-b8a3-9c0d8c264e7a | wap-integrator-2.md | enum-fields-native merge d13e0e296 on 23f15abd7, hello green, NOT pushed: push after reboot |
| wap-99 | (find by name: /sessions wap-99) | wap-99.md | walkless A landed with 23f15abd7; free |
| wap-memory | 612e90d6-7b0f-4fad-883b-6723125059c1 | wap-memory.md | #260 choice join, wip-s7-choice-join d7686a044 |
| wap-worker-4 | 79fc6cf6-d7b5-4be6-9381-acbd3183b3d6 | wap-worker-4.md | enum sound wip-enum-fields-sound 9fc0c99e2; then gpu.wap |
| wap-t4e-port | fb1249d1-0d1b-4ba4-9ea5-2d1dab805881 | wap-t4e-port.md | #255 wip-s7-nat-narrowing 83c17cde2 (real tip 032e86845); meters rose, rebase on b21e4ca13+ and explain |
| wap-fable-match | 801bc21f-9f67-42e3-83a3-bbc58f62b086 | wap-fable-match.md | #262 HELPERS/TYPED_HELPERS probe (interrupted) |
| wap-int-split | 8534d63d-5498-4c11-8709-16df5f3de8c7 | wap-int-split.md | #258 wip-s7-body-headed 5311f8629: 127:35 gone (rejected 2); rerun main baseline + walked, then shape/tip to me |
| wap-worker | dd3d499b-c415-41e0-98e3-6412d55a2731 | wap-worker.md | walkless D wip-walkless-d e74c6aa53; cloud land-cloud-walkless-d running |
| wap-worker-5 | 98ad2445-85ca-4169-95ae-8acbd5b16a48 | wap-worker-5.md | group C: last red = match_term ø on generic Stack<T> (family-index check?); rerun probe; then walk deletion |
| wap-miner | 4d044b4e-22e1-457f-afa7-77aefe2b2379 | wap-miner.md | walk map fixed; owes: error-fact site count + buckets |
| wap-tests | de6ad463-dbda-4641-8316-d2f4a858ecef | wap-tests.md | all on main |
| wap-vitals | fcf7d2bb-f502-4944-ba24-22e3853da8de | wap-vitals.md | warp commit 9e1d989a74 unpushed on warp main |
| wap-samples | (find by name) | wap-samples.md | samples-bend playground-bend e8d29fa5e, clean |
| bin-alexa-plus-migration | ab111832-aea2-4322-90ec-82a7fc72a62d (cwd ~/dev/bin) | ~/dev/bin/alexa-plus-migration.md | Alexa+ migration |

## State
- main 23f15abd7 (+ later): walked 0 (K7 gate in), rejected 3 (HELPERS primitives.wap:137, lists.wap:27; core_place type_notation.wap:127), empty roots 8, by effect 2.
- Job slots: 3 (memory free 36% at 14:53); back to 4 when ≥ 40%.
- Waiting on me: t4e-port #255 site list; int-split core_place shape/tip; wap-worker walkless D list; miner error-fact count (vitals line if > 0); worker-4 sound/native results.
- User decisions today: rewrite rejected sites (rows 1–4 done); by-effect own meter now, state theory later (#261); all `*_AT` constants → enums (emit, types landed; native OKed; sound, gpu next); core_place core fix OK; #263 dropped ("we don't do edge cases").
- Cards: #250, #260 (wap-memory), #261, #264 (subset erased in type-as-value, unowned).
- After the walk deletion lands clean: major tag, iMessage to info@pannous.com, then the ?? → or sweep.
