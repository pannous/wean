# The small judge, attacked on Linux  

Commit `4a5e90f`, Lean 4.34.1, 4 cores, 16 GB.  

## 1. The counted programs  

`counted.sh`: exit 0. `deep.sh`: exit 0. `deep.sh --wide`: exit status in the last line. No status 134.  

```
✓ both stacks take from one number
✓ one more is enough
✓ so many are not
✓ 101 pages are enough
✓ 100 are not
✓ a program that does not count is refused, not run without a limit
✓ a limit that is no number too
✓ without a limit nothing is said
exit 0

✓ calls within the limit: 10000, 2023488 steps
✓ what is given back is there anew: 1000000, 169356533 steps
✓ a loop takes no depth: 10000000, 1600337658 steps
✓ nor do two that end by calling each other: 0 left, 980333956 steps
✓ calls beyond the limit: Error: stopped as its calls go too deep
exit 0

--wide
✓ calls within the limit: 10000, 2030927 steps
✓ what is given back is there anew: 1000000, 169363969 steps
✓ a loop takes no depth: 10000000, 1600345250 steps
✓ nor do two that end by calling each other: 0 left, 980341390 steps
✓ calls beyond the limit: Error: stopped as its calls go too deep
exit 0
```
