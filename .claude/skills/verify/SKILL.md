---  
name: verify  
description: Check a wap change before handoff - hello, then the test areas it touches, in the background. Use before every handoff or "done".  
---  

Run from your own worktree root (never the shared main checkout), in the background, and read each exit code:  

1. `bash test/wap/test_hello.sh` - the tree's compiler, built from the seed, says hello. Red here holds the branch.  
2. `bash test/wap/run.sh --wait <area>...` - the areas the change touches (test/test_<area>.wap, test/wap/test_<area>.sh); include `_wanted` areas you touched and compare reds with test/reds.txt (strip [OS] tags).  
3. More than a few areas or the whole suite: push `land-cloud-<branch>` (procedure.md, Testing), never the full run.sh on the Mac.  

Report: hello status, areas run, new reds vs reds.txt. Instruction counts and the census come after landing, never before.  
