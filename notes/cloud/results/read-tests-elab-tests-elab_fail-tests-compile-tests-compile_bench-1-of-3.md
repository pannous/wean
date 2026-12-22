# read: tests/elab tests/elab_fail tests/compile tests/compile_bench, part 1 of 3  

Commit 479cc7f, Linux x86_64, 1183 of 1183 files, 2026-12-22 16:21:23.  

```
differs	lean/tests/elab/async_dns.lean	exit 1: 0a1,2 > async_dns.lean:65:0-65:5: error: unknown node or service (error code: 3008) > async_dns.lean:72:0-72:5: error: expected 'dns.google', got '8.8.8.8' 
differs	lean/tests/elab/file_not_found.lean	exit 1: 0a1,5 > file_not_found.lean:53:0-53:5: error: expected an error, but the action succeeded > file_not_found.lean:52:0-52:11: error: ❌️ Docstring on `#guard_msgs` does not match generated me
differs	lean/tests/elab/float_conversions.lean	exit 1: 0a1,10 > float_conversions.lean:181:0-181:5: error: check failed > float_conversions.lean:180:0-180:11: error: ❌️ Docstring on `#guard_msgs` does not match generated message: >  
differs	lean/tests/elab/kernel_maxheartbeats.lean	exit 1: 0a1,11 > kernel_maxheartbeats.lean:13:0-13:8: error: (kernel) declaration type mismatch, 'ack_4_4' has type >   100000 = 100000 > but it is expected to have type 
not-made	lean/tests/compile_bench/parser.lean	 
not-made	lean/tests/compile_bench/watchdogRss.lean	 
too-slow	lean/tests/compile_bench/http_server_tcp.lean	over 120 s 
too-slow	lean/tests/elab/levenshtein.lean	over 120 s 
   1174 alike
      4 differs
      1 left-out
      2 not-made
      2 too-slow
```

## The causes

Of the 8 files that are not alike, 3 differ because of wean, 1 is only slow, and 4 are the box's. There is no `WORST` in this job. No false declaration was seen accepted; by its limit alone the kernel accepts a true one that Lean gives up on (below).
The last run of this part (commit 6317861) had 1134 alike.

| files | cause | whose |
|---|---|---|
| 1 | a task made by `bind` is never freed, so a socket in it is never closed: `http_server_tcp` waits for ever | wean: `wean/Runtime/Task.lean:217`, `runUse` |
| 1 | the kernel counts steps where Lean counts allocations: `kernel_maxheartbeats` | wean: `wean/Kernel/Environment.lean:262`, `outsideOf` |
| 1 | the word has 32 bits: `float_conversions` | wean |
| 1 | interpreted code is about 6 times slower: `levenshtein` is alike after 127 s, run alone | wean, only slow |
| 2 | the 120 s for making a program, with 4 at once: `parser` and `watchdogRss` | the box: each takes 71 and 76 s alone, then ends with 0 and prints nothing, as expected |
| 1 | no name server is reached: `async_dns` | the box: Lean gives the same two errors |
| 1 | root may write a read-only file: `file_not_found` | the box: Lean fails alike; without root's capabilities both pass |

## The smallest reproducers

`lean` is the toolchain's, `wean` is `data/lean/wean/bin/lean`, both called with the file alone.

### A task made by `bind` is never freed (http_server_tcp)

```lean
def files : IO Nat := return (← System.FilePath.readDir "/proc/self/fd").size
#eval show IO Unit from do
  let before ← files
  for _ in [0:10] do
    let opened ← IO.asTask (some <$> IO.FS.Handle.mk "/dev/null" .read)
    discard <| IO.wait (opened.bind fun file => .pure file)
  IO.println ((← files) - before)
```

- lean: `0`
- wean: `10`

`IO.bindTask` does the same. `Task.map`, `IO.mapTask`, `IO.asTask` and promises leave nothing open. As every `Async` is made of such binds, each socket that passes through one stays open, with all else the task holds.

In `runUse` a use of the kind `.same`, which only a bind makes, ends with `giveValue target value`, while the other branch also does `drop target`. This looks like the missing release; it was read, not tried.

As the test meets it: the server closes its connection only by letting go of the socket (`lean/src/Std/Http/Transport.lean:48`), so the client's `recv?` never gives `none`. It waits without using the processor, already with 1 request in place of 500. With `conn.shutdown` added after `serveConnection` all four scenarios end, the whole file in 3 s.

```lean
import Std.Async
open Std.Async Std.Net
def pair : Async (TCP.Socket.Client × TCP.Socket.Client) := do
  let server ← TCP.Socket.Server.mk
  server.bind (SocketAddressV4.mk (.ofParts 127 0 0 1) 0)
  server.listen 128
  let addr ← server.getSockName
  let client ← TCP.Socket.Client.mk
  client.connect addr
  let conn ← server.accept
  return (client, conn)
#eval show IO Unit from do
  let client ← (do return (← pair).1).block
  let got ← (client.recv? 1024).block
  IO.println s!"{got.map ByteArray.size}"
```

- lean: `none`
- wean: no end (stopped after 15 s)

### The kernel's heartbeats (kernel_maxheartbeats)

```lean
import Lean
open Lean Meta
def fib : Nat → Nat | 0 => 0 | 1 => 1 | n+2 => fib (n+1) + fib n
run_meta
  let value := mkNatLit 354224848179261915075
  let type ← mkEq (← mkAppM ``fib #[mkNatLit 100]) value
  let made := (← getEnv).addDeclCore 5000 0 (.thmDecl { name := `t, levelParams := [], type, value := ← mkEqRefl value }) none
  IO.println (match made with | .error .deterministicTimeout => "timeout" | .error _ => "another error" | .ok _ => "added")
```

- lean: `timeout`
- wean: `added`

The theorem is true. The limit does end wean's kernel, only later, as `mostHeartbeats` is taken as a number of steps. The true `fib n = …` with other limits, lean / wean:

| limit | n = 10 | 100 | 1000 | 3000 |
|---|---|---|---|---|
| 500 | timeout / added | timeout / timeout | timeout / timeout | timeout / timeout |
| 5000 | added / added | timeout / added | timeout / timeout | timeout / timeout |
| 50000 | added / added | added / added | timeout / added | timeout / timeout |
| 500000 | added / added | added / added | added / added | added / added |

In the test both refuse `fib 10000 = 100000`, which is false: Lean with `(kernel) deterministic timeout`, wean with `declaration type mismatch`.

### The width of `ISize` (float_conversions)

```lean
#eval (4000000000 : Float).toISize
#eval System.Platform.numBits
```

- lean: `4000000000`, `64`
- wean: `2147483647`, `32`

### Interpreted code (levenshtein)

```lean
def sum (n : Nat) : Nat := Id.run do
  let mut s := 0
  for i in [0:n] do s := s + i
  return s
#eval show IO Unit from do
  let before ← IO.monoMsNow
  let s ← IO.lazyPure fun _ => sum 2000000
  IO.println s!"{s} {(← IO.monoMsNow) - before} ms"
```

- lean: `1999999000000 436 ms`
- wean: `1999999000000 2813 ms`

Lean needs 25 s for the whole test, measured while the part ran.

## The box

4 cores, 16 GB of memory, 24 minutes for the part and 5 for the setup and the checks, `RUNNERS=4`. Small reproducers were run on the same box while the part went on. Every step of the note worked as written; the seed's 404 for a Linux archive is the one it names. The 120 s that `test/backend/compare.sh` gives to the making of a program are too few for one that holds all of `Lean` when 4 are made at once here.
