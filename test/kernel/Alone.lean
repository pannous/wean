/-
A module's own declarations for the kernels to be compared on (test/kernel/alone.sh): in lean4export's format, with all
they need, but the theorems of other modules as axioms of the same type, for those are checked where they are proven.
So every module of Lean is one small file, and all of them together are all of Lean.
  alone <Module> <file.ndjson>
-/
import Lean
import Export
open Lean

/-- The constants met on the way to a module's own, each looked through once. -/
abbrev Walk := StateT NameSet M

/-- The constants a literal needs, which no term names. -/
def literalNeeds : List Name := [``Nat, ``Char.ofNat, ``String.ofList]

def dumpAxiom (theoremInfo : TheoremVal) : M Unit := do
  for needed in theoremInfo.type.getUsedConstants do dumpConstant needed
  modify fun state => { state with visitedConstants := state.visitedConstants.insert theoremInfo.name }
  let stated := Json.mkObj [
    ("name", ← dumpName theoremInfo.name),
    ("levelParams", ← dumpUparams theoremInfo.levelParams),
    ("type", ← dumpExpr theoremInfo.type),
    ("isUnsafe", false)]
  IO.println (Json.mkObj [("axiom", stated)]).compress

/-- States every theorem of another module that this constant needs, before the exporter comes to it. -/
partial def stateForeign (isOwn : Name → Bool) (name : Name) : Walk Unit := do
  if (← get).contains name then return
  modify (·.insert name)
  let some info := (← read).env.find? name | return
  let through (term : Expr) := do for needed in term.getUsedConstants do stateForeign isOwn needed
  through info.type
  match info with
  | .thmInfo value => if isOwn name then through value.value else dumpAxiom value
  | .defnInfo value => through value.value
  | .opaqueInfo value => through value.value
  | .inductInfo value => for other in value.all ++ value.ctors do stateForeign isOwn other
  | .ctorInfo value => stateForeign isOwn value.induct
  | .recInfo value => for other in value.all do stateForeign isOwn other
  | .axiomInfo _ | .quotInfo _ => return

def main : List String → IO UInt32
  | [moduleText, file] => do
    initSearchPath (← findSysroot)
    let moduleName := moduleText.toName
    let env ← importModules #[{ module := moduleName }] {}
    let some index := env.getModuleIdx? moduleName | throw <| IO.userError s!"no module {moduleName}"
    let isOwn name := env.getModuleIdxFor? name == some index
    let own := env.header.moduleData[index]!.constNames
    IO.FS.withFile file .write fun handle => do
      let _ ← IO.setStdout (.ofHandle handle)
      M.run env do
        initState env
        dumpMetadata
        StateT.run' (s := {}) do
          for name in literalNeeds.toArray ++ own do
            if (env.find? name).isSome then
              stateForeign isOwn name
              dumpConstant name
      (← IO.getStdout).flush
    return 0
  | _ => do IO.eprintln "usage: alone <Module> <file.ndjson>"; return 2
