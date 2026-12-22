/-
Lean's own kernel as the oracle of wean's (test/kernel/oracle.sh judge): reads an export file and gives its declarations,
one after the other, to the installed Lean's kernel. One line each, by the first name declared:
  accepted <name>
  refused <name>: <reason>
  differs <name>: <part>   the kernel accepts the declaration, and derives something else than the file states beside it
A refused declaration is left out of the environment, so what uses it is refused too.
-/
import Lean
import Export.Parse
open Lean Export.Parse

/-- A kernel error's kind, one word where the message would need a pretty printer's context. -/
def reasonOf : Kernel.Exception → String
  | .unknownConstant _ name => s!"unknown constant {name}"
  | .alreadyDeclared _ name => s!"already declared {name}"
  | .declTypeMismatch .. => "declaration type mismatch"
  | .declHasMVars .. => "metavariables"
  | .declHasFVars .. => "free variables"
  | .funExpected .. => "function expected"
  | .typeExpected .. => "type expected"
  | .letTypeMismatch .. => "let type mismatch"
  | .exprTypeMismatch .. => "expression type mismatch"
  | .appTypeMismatch .. => "application type mismatch"
  | .invalidProj .. => "invalid projection"
  | .thmTypeIsNotProp .. => "theorem type is no proposition"
  | .other message => message
  | .deterministicTimeout => "timeout"
  | .excessiveMemory => "memory"
  | .deepRecursion => "deep recursion"
  | .interrupted => "interrupted"

/-- A declaration as the kernel takes it, and what the file states beside it that the kernel derives by itself. -/
structure Stated where
  name : Name
  declaration : Declaration
  /-- What differs between the file and the environment the declaration made, if anything. -/
  difference : Kernel.Environment → M (Option String) := fun _ => pure none

abbrev Fields := Std.TreeMap.Raw String Json

def fieldsOf : Json → M Fields
  | .obj fields => pure fields
  | _ => fail "an object expected"
def listAt (fields : Fields) (keys : List String) : M (Array Json) := do
  let some (Json.arr items) := (keys.findSome? fun key => fields[key]? : Option Json) | fail s!"no list {keys.head!}"
  return items
def numberAt (fields : Fields) (key : String) : M Nat := do
  let some (.num (value : Nat)) := fields[key]? | fail s!"no number {key}"
  return value
def nameAt (fields : Fields) (key : String) : M Name := do getName (← numberAt fields key)
def typeAt (fields : Fields) : M Expr := do getExpr (← numberAt fields "type")
def namesAt (fields : Fields) (key : String) : M (List Name) := do getNameList (← listAt fields [key])

/-- The first stated field that the kernel's value does not equal; a field the file leaves out is not compared. -/
def unequal (stated : Fields) (derived : List (String × Json)) : Option String :=
  derived.findSome? fun (key, value) => if (stated[key]?).all (· == value) then none else some key

/-- An inductive declaration by what the kernel reads of it. Format 3.0 names the lists otherwise, format 3.2 has other flags. -/
def statedInductive (data : Fields) : M Stated := do
  let types ← (← listAt data ["types", "inductiveVals"]).mapM (fieldsOf ·)
  let ctors ← (← listAt data ["ctors", "constructorVals"]).mapM (fieldsOf ·)
  let recursors ← (← listAt data ["recs", "recursorVals"]).mapM (fieldsOf ·)
  let some main := types[0]? | fail "an inductive declaration of no type"
  let ctorsByName ← ctors.mapM fun ctor => return (← nameAt ctor "name", ← typeAt ctor)
  let inductives ← types.toList.mapM fun type => do
    let named ← (← namesAt type "ctors").mapM fun name => do
      let some (_, ctorType) := ctorsByName.find? (·.1 == name) | fail s!"no constructor {name}"
      return { name, type := ctorType : Constructor }
    return { name := ← nameAt type "name", type := ← typeAt type, ctors := named : InductiveType }
  let isUnsafe := main["isUnsafe"]? == some (.bool true)
  let declaration := .inductDecl (← namesAt main "levelParams") (← numberAt main "numParams") inductives isUnsafe
  let difference env := do
    for (part, stated) in types.map ("type", ·) ++ ctors.map ("constructor", ·) ++ recursors.map ("recursor", ·) do
      let name ← nameAt stated "name"
      let some info := env.find? name | return some s!"{part} {name} is not made"
      if info.levelParams != (← namesAt stated "levelParams") then return some s!"{name} levelParams"
      if info.type != (← typeAt stated) then return some s!"{name} type"
      let flag := unequal stated <| match info with
        | .inductInfo value => [("numParams", value.numParams), ("numIndices", value.numIndices),
            ("numNested", value.numNested), ("isRec", value.isRec), ("isUnsafe", value.isUnsafe), ("isReflexive", value.isReflexive)]
        | .ctorInfo value => [("cidx", value.cidx), ("numParams", value.numParams), ("numFields", value.numFields), ("isUnsafe", value.isUnsafe)]
        | .recInfo value => [("numParams", value.numParams), ("numIndices", value.numIndices), ("numMotives", value.numMotives),
            ("numMinors", value.numMinors), ("k", value.k), ("isUnsafe", value.isUnsafe)]
        | _ => []
      if let some key := flag then return some s!"{name} {key}"
      match info with
      | .inductInfo value => if value.all != (← namesAt stated "all") then return some s!"{name} all"
      | .ctorInfo value => if value.induct != (← nameAt stated "induct") then return some s!"{name} induct"
      | .recInfo value =>
        if value.all != (← namesAt stated "all") then return some s!"{name} all"
        let rules ← (← listAt stated ["rules"]).toList.mapM fun rule => do
          let rule ← fieldsOf rule
          return (← nameAt rule "ctor", ← numberAt rule "nfields", ← getExpr (← numberAt rule "rhs"))
        if value.rules.map (fun rule => (rule.ctor, rule.nfields, rule.rhs)) != rules then return some s!"{name} rules"
      | _ => return some s!"{part} {name} is of another kind"
    return none
  return { name := inductives.head!.name, declaration, difference }

/-- The declaration of a constant that is stated whole. -/
def statedConstant (info : ConstantInfo) : M Stated := do
  let declaration ← match info with
    | .axiomInfo value => pure <| .axiomDecl value
    | .defnInfo value => pure <| .defnDecl value
    | .thmInfo value => pure <| .thmDecl value
    | .opaqueInfo value => pure <| .opaqueDecl value
    | .quotInfo _ => pure .quotDecl
    | _ => fail s!"{info.name} stands outside its type's declaration"
  let difference env := pure <| match env.find? info.name with
    | none => some "is not made"
    | some made => if made.levelParams == info.levelParams && made.type == info.type then none else some "type"
  return { name := info.name, declaration, difference }

/-- What a line declares; nothing if it states a name, a level or a term. -/
def statedBy (line : String) : M (Option Stated) := do
  if let some (.obj data) := (← parseJsonObj line)["inductive"]? then return some (← statedInductive data)
  let before := (← get).constOrder.size
  -- a name declared again is for the kernel to refuse, not for the reader
  modify fun state => { state with constMap := {} }
  parseItem line
  let state ← get
  match state.constOrder[before]? with
  | none => return none
  | some name => return some (← statedConstant state.constMap[name]!)

partial def judgeLines (env : Kernel.Environment) : M Unit := do
  let line ← (← get).stream.getLine
  if line.isEmpty then return
  let some stated ← statedBy line | judgeLines env
  -- the four parts of the quotient are four lines of the file and one declaration of the kernel
  let known := stated.declaration matches .quotDecl && (env.find? ``Quot) matches some (.quotInfo _)
  let after : Except String Kernel.Environment := if known then .ok env else
    (env.addDeclCore 0 0 stated.declaration none).mapError reasonOf
  match after with
  | .error reason =>
    IO.println s!"refused {stated.name}: {(reason.splitOn "\n").head!}"
    judgeLines env
  | .ok after =>
    IO.println <| match ← stated.difference after with
      | some part => s!"differs {stated.name}: {part}"
      | none => s!"accepted {stated.name}"
    judgeLines after

def main (files : List String) : IO Unit := do
  for file in files do
    IO.FS.withFile file .read fun handle => do
      -- caught here and not at each line: whoever catches keeps the state before, and all its tables would be copied
      try discard <| M.run (do parseMdata; judgeLines (← mkEmptyEnvironment).toKernelEnv) (.ofHandle handle)
      catch problem => IO.println s!"unreadable: {problem}"
