import Lean
open Lean Meta Elab

initialize first : IO.Ref (Array String) ← do IO.println "first"; IO.mkRef #["first"]
initialize second : IO.Ref Nat ← do IO.println s!"second after {← first.get}"; IO.mkRef 7
builtin_initialize third : IO.Ref Nat ← do IO.println s!"third after {← second.get}"; IO.mkRef 1
initialize registerTraceClass `border
@[init] def fourth : IO Unit := do IO.println s!"fourth after {← third.get}"
@[builtin_init] def fifth : IO Unit := IO.println "fifth"

/-- closures of the program in the library's sorts, maps and tasks -/
def shuffled (n : Nat) : Array Nat := (Array.range n).map fun i => (i * 7919) % n

structure Point where
  x : Nat
  y : Float
  deriving Repr, ToJson, FromJson, BEq, Inhabited

def bad (n : Nat) : IO Nat := throw (.userError s!"bad {n}")
def big := 2 ^ 200 + 1
def lazy : Thunk Nat := Thunk.mk fun _ => 5

def proved : MetaM String := do
  let e ← mkEq (mkNatAdd (mkNatLit 3) (mkNatLit 4)) (mkNatLit 7)
  let ok ← isDefEq (← whnf (mkNatAdd (mkNatLit 3) (mkNatLit 4))) (mkNatLit 7)
  return s!"{← ppExpr e} {ok}"

/-- Values, tasks and errors go between the program's code and Lean's, and its initializers run in their order. -/
unsafe def main (arguments : List String) : IO UInt32 := do
  IO.println s!"{arguments} {← second.get} {big}"
  IO.println s!"{(shuffled 1000).qsort (· < ·) |>.foldl (· * 31 + · % 1009) 0 |> (· % 1000003)}"
  let point : Point := { x := 3, y := 1.5 }
  IO.println s!"{repr point} {toJson point} {(fromJson? (toJson point) : Except String Point).toOption == some point} {hash point.x}"
  let tasks ← (Array.range 8).mapM fun i => IO.asTask (prio := .dedicated) do
    first.modify (·.push s!"t")
    return (shuffled (1000 + i)).foldl (· + ·) 0
  for task in tasks do IO.println s!"{← IO.ofExcept (← IO.wait task)}"
  IO.println s!"{(← first.get).size} {lazy.get + lazy.get}"
  try discard <| bad 3 catch e => IO.println s!"caught {e}"
  initSearchPath (← findSysroot)
  enableInitializersExecution
  let env ← importModules #[{ module := `Lean }] {} (loadExts := true)
  let (text, _) ← proved.toIO { fileName := "", fileMap := default } { env } 
  IO.println text
  let ofName (α) (name : Name) : IO α := IO.ofExcept (env.evalConst α {} name)
  IO.println s!"{(← ofName (Nat → Nat → Nat) ``Nat.gcd) 12 18} {(← ofName (String → Nat) ``String.length) "abcd"}"
  let source := "def f (n : Nat) := (List.range n).foldl (· + ·) 0\n#eval f 100\nexample : 1 + 1 = 3 := by decide\ntheorem t (a b : Nat) : a + b = b + a := by omega\n#print axioms t"
  let input := Parser.mkInputContext source "<input>"
  let state ← IO.processCommands input {} (Command.mkState env {} {})
  for message in state.commandState.messages.toList do IO.print (← message.toString)
  return 3
