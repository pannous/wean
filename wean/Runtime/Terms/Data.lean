import wean.Runtime.Terms.Shared

/-!
The word that every level and term carries: its hash, its depth, and what occurs in it (`kernel/level.cpp`,
`kernel/expr.cpp`).
-/

namespace Runtime.Terms
open Backend.Layout

def mostLevelDepth : Nat := 0xffffff
def mostTermDepth : UInt64 := 0xff
def mostVariables : Nat := 0xfffff

/-- Where the parts of the word begin; what occurs in a term are four bits from `occursAt` on. -/
def levelOccursAt : UInt64 := 32
def levelDepthAt : UInt64 := 40
def termDepthAt : UInt64 := 32
def termOccursAt : UInt64 := 40
def termRangeAt : UInt64 := 44

@[inline] def flag (value : Bool) (place : UInt64) : UInt64 := value.toUInt64 <<< place
@[inline] def lowHalf (hash : UInt64) : UInt64 := hash &&& 0xffffffff

def panicWith (message : String) : BaseIO Unit := stopWith s!"INTERNAL PANIC: {message}"

@[export lean_level_mk_data]
def levelData (hash : UInt64) (depth : Nat) (hasMeta hasParameter : Bool) : BaseIO UInt64 := do
  if depth > mostLevelDepth then panicWith "universe level depth is too big"
  return lowHalf hash ||| flag hasMeta levelOccursAt ||| flag hasParameter (levelOccursAt + 1) |||
    depth.toUInt64 <<< levelDepthAt

@[export lean_expr_mk_data]
def termData (hash : UInt64) (range : Nat) (depth : UInt32) (hasFree hasMeta hasLevelMeta hasParameter : Bool) :
    BaseIO UInt64 := do
  if range > mostVariables then panicWith "too many bound variables"
  return lowHalf hash ||| min depth.toUInt64 mostTermDepth <<< termDepthAt ||| flag hasFree termOccursAt |||
    flag hasMeta (termOccursAt + 1) ||| flag hasLevelMeta (termOccursAt + 2) |||
    flag hasParameter (termOccursAt + 3) ||| range.toUInt64 <<< termRangeAt

@[export lean_expr_mk_app_data]
def applicationData (function argument : UInt64) : UInt64 :=
  let depth := max (function >>> termDepthAt &&& mostTermDepth) (argument >>> termDepthAt &&& mostTermDepth) + 1
  let range := max (function >>> termRangeAt) (argument >>> termRangeAt)
  lowHalf (mixHash function argument) ||| min depth mostTermDepth <<< termDepthAt |||
    (function ||| argument) &&& (0xf <<< termOccursAt) ||| range <<< termRangeAt

@[export lean_expr_data, inline]
def dataOf (term : Address) : BaseIO UInt64 := do
  let fields ← load8 (term.past otherAt)
  load64 ((term + word fields).past fieldsAt)

end Runtime.Terms
