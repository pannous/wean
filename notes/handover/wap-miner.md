# wap-miner handover

Role: walk checker. On each landing notice run `bash data/s7-walk-map/run.sh <landed merge> <its first parent>` and
reply "lost / new" for walks, rejections and term-less keeps (empty root / by effect / error fact) to the integrator;
the supervisor and author when a site is lost or a meter rises.

- Worktree: none; tools in the main checkout's data/s7-walk-map/ (ignored). Runs in runs/patch-<patch.py hash>/<rev>/.
- Nothing running or waiting. Last check: enum-fields-native d39e19444 vs f6f7234e6, unchanged (0 / 3 / 6).
