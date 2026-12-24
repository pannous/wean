import wean.Backend.Foreign
import wean.Runtime.World
import wean.Runtime.System
import Lean.Compiler.ExternAttr
import Lean.Compiler.IR.Basic

/-!
Functions that a package brings as compiled C, called by interpreted code. A compiled program has them as imports of its
own (`Backend/Emit.lean`).
-/

namespace Runtime
open Backend.Layout

namespace C
@[extern wasm "c.dlopen"] opaque dlopen (path : Address) (how : Wide) : BaseIO Wide
@[extern wasm "c.dlsym"] opaque dlsym (library : Wide) (name : Address) : BaseIO Wide
@[extern wasm "c.dlerror"] opaque dlerror : BaseIO Wide
/-- Calls a function of C with a row of whole numbers and one of `double`s, `Backend.Foreign.mostNumbers` each. -/
@[extern wasm "wean.call"] opaque call (function : Wide) (whole floats : Address) (givesFloat : Wide) : BaseIO Wide
end C

namespace Foreign
open Lean Lean.IR Backend.Foreign

/-- All names of the library are looked up at once (`RTLD_NOW`). -/
@[inline] def allNow : Wide := 2

initialize libraries : IO.Ref (Array Wide) ← IO.mkRef #[]

def load (path : String) : IO Unit := do
  let how := allNow ||| (← numbers).forOthers
  let library ← placed path fun path => C.dlopen (textBytes path) how
  if library == 0 then
    throw (.userError s!"error loading library, {(valueAt (← textOfC (← C.dlerror)) : String)}")
  libraries.modify fun known => if known.contains library then known else known.push library

/-- Where the function of a declaration is, if a library that is loaded has it. -/
def function? (data : ExternAttrData) : BaseIO (Option Wide) := do
  let some (.standard _ symbol) := getExternEntryFor data `c | return none
  for library in ← libraries.get do
    let function ← placed symbol fun symbol => C.dlsym library (textBytes symbol)
    if function != 0 then return some function
  return none

def rowOf (numbers : Array UInt64) : ByteArray :=
  (numbers ++ Array.replicate (mostNumbers - numbers.size) 0).foldl (init := .empty) fun row number =>
    row ++ bytesOfNumber number 8

/-- What the type holds of C's result, whose other bits mean nothing. -/
def narrowed (type : IRType) (value : UInt64) : UInt64 :=
  match type with
  | .uint8 => value &&& 0xff
  | .uint16 => value &&& 0xffff
  | .uint32 | .float32 => value &&& 0xffffffff
  | _ => value

def call (name : Name) (function : Wide) (given : Array (IRType × UInt64)) (type : IRType) : BaseIO UInt64 := do
  if let some reason := refusal? (given.map (·.1)) type then stopWith s!"nobody provides {name}, {reason}"
  let (floats, whole) := given.partition (isFloat ·.1)
  let result ← onBytes (rowOf (whole.map (·.2))) fun whole _ => onBytes (rowOf (floats.map (·.2))) fun floats _ =>
    C.call function whole floats (if isFloat type then 1 else 0)
  return narrowed type result

end Runtime.Foreign
