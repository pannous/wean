import Backend.Wasm
import Std.Data.HashMap

/-!
What a runtime declaration means as WebAssembly: the words of `@[extern wasm inline "#1 i32.load offset=4"]`.
A word is an argument `#k`, an instruction by its name in the text format, or a place of the module's memory.
Without any `#k` all arguments come first, in their order.
-/

namespace Backend
open Wasm

/-- An address that is known when all of the module is written. -/
inductive Landmark where
  /-- Where static data ends and the heap begins. -/
  | heap
  /-- The functions and constants that can be asked for by name, and the modules whose initializers the start runs, as
  `Emit.lean` writes them. -/
  | functions | modules
  deriving Inhabited

def Landmark.count : Nat := Landmark.modules.ctorIdx + 1

inductive Word where
  | argument (index : Nat)
  | instruction (code : Instruction)
  | landmark (landmark : Landmark)
  /-- Where the function exported under a name stands in the table. -/
  | place (symbol : String)
  deriving Inhabited

private def comparisons := ["eq", "ne", "lt_s", "lt_u", "gt_s", "gt_u", "le_s", "le_u", "ge_s", "ge_u"]
private def floatComparisons := ["eq", "ne", "lt", "gt", "le", "ge"]
private def arithmetic := ["clz", "ctz", "popcnt", "add", "sub", "mul", "div_s", "div_u", "rem_s", "rem_u", "and", "or",
  "xor", "shl", "shr_s", "shr_u", "rotl", "rotr"]
private def floatArithmetic := ["abs", "neg", "ceil", "floor", "trunc", "nearest", "sqrt", "add", "sub", "mul", "div",
  "min", "max", "copysign"]
private def signs (operation : String) := [operation ++ "_s", operation ++ "_u"]
private def allOf (type : String) (operations : List String) := operations.map (type ++ "." ++ ·)

/-- The instructions without operands, in the order of their codes from `firstPlain` on. -/
private def plainNames : List String :=
  allOf "i32" ("eqz" :: comparisons) ++ allOf "i64" ("eqz" :: comparisons) ++
  allOf "f32" floatComparisons ++ allOf "f64" floatComparisons ++
  allOf "i32" arithmetic ++ allOf "i64" arithmetic ++
  allOf "f32" floatArithmetic ++ allOf "f64" floatArithmetic ++
  allOf "i32" ("wrap_i64" :: signs "trunc_f32" ++ signs "trunc_f64") ++
  allOf "i64" (signs "extend_i32" ++ signs "trunc_f32" ++ signs "trunc_f64") ++
  allOf "f32" (signs "convert_i32" ++ signs "convert_i64" ++ ["demote_f64"]) ++
  allOf "f64" (signs "convert_i32" ++ signs "convert_i64" ++ ["promote_f32"]) ++
  ["i32.reinterpret_f32", "i64.reinterpret_f64", "f32.reinterpret_i32", "f64.reinterpret_i64"] ++
  ["i32.extend8_s", "i32.extend16_s", "i64.extend8_s", "i64.extend16_s", "i64.extend32_s"]
private def firstPlain : Nat := 0x45

/-- Loads and stores, in the order of their codes from `firstMemory` on. -/
private def memoryNames : List String :=
  ["i32.load", "i64.load", "f32.load", "f64.load"] ++
  allOf "i32" (signs "load8" ++ signs "load16") ++ allOf "i64" (signs "load8" ++ signs "load16" ++ signs "load32") ++
  ["i32.store", "i64.store", "f32.store", "f64.store", "i32.store8", "i32.store16",
   "i64.store8", "i64.store16", "i64.store32"]
private def firstMemory : Nat := 0x28

private def saturating : List String :=
  allOf "i32" (signs "trunc_sat_f32" ++ signs "trunc_sat_f64") ++
  allOf "i64" (signs "trunc_sat_f32" ++ signs "trunc_sat_f64")
private def prefixed : UInt8 := 0xfc

private def codes : Std.HashMap String (Array UInt8) :=
  .ofList <|
    plainNames.zipIdx.map (fun (name, at_) => (name, #[(firstPlain + at_).toUInt8])) ++
    saturating.zipIdx.map (fun (name, at_) => (name, #[prefixed, at_.toUInt8])) ++
    [("unreachable", #[0x00]), ("drop", #[0x1a]), ("select", #[0x1b]), ("memory.size", #[0x3f, 0]),
     ("memory.grow", #[0x40, 0]), ("memory.copy", #[prefixed, 10, 0, 0]), ("memory.fill", #[prefixed, 11, 0]),
     ("table.size", #[prefixed, 16, 0])]

private def memoryCodes : Std.HashMap String UInt8 :=
  .ofList <| memoryNames.zipIdx.map fun (name, at_) => (name, (firstMemory + at_).toUInt8)

def named (name : String) : Instruction :=
  match codes[name]? with
  | some code => .plain code
  | none => panic! s!"no instruction {name}"

def onMemory (name : String) (offset : Nat) : Instruction :=
  match memoryCodes[name]? with
  | some code => .memory code 0 offset
  | none => panic! s!"no instruction {name}"

structure Pattern where
  words : Array Word
  /-- Whether a value is left. -/
  gives : Bool
  deriving Inhabited

/-- All arguments in their order, then the words. -/
def Pattern.afterArguments (arity : Nat) (words : Array Word) (gives : Bool) : Pattern :=
  { words := (Array.range arity).map Word.argument ++ words, gives }

private def leavesNothing (word : String) : Bool :=
  (word.splitOn ".store").length > 1 || word == "memory.copy" || word == "memory.fill"

/-- The number a word ends with, `#3` or `offset=8`. -/
private def numberAfter (start word : String) : Option Nat :=
  if word.startsWith start then (word.drop start.length).toNat? else none

private partial def wordsOf : List String → Except String (List Word)
  | [] => return []
  | "heap" :: rest => return .landmark .heap :: (← wordsOf rest)
  | "functions" :: rest => return .landmark .functions :: (← wordsOf rest)
  | "modules" :: rest => return .landmark .modules :: (← wordsOf rest)
  | "place" :: symbol :: rest => return .place symbol :: (← wordsOf rest)
  | word :: next :: rest => do
    if let (some code, some offset) := (memoryCodes[word]?, numberAfter "offset=" next) then
      return .instruction (.memory code 0 offset) :: (← wordsOf rest)
    if let ("i32.const", some value) := (word, next.toNat?) then
      return .instruction (.constI32 value.toUInt32) :: (← wordsOf rest)
    if let ("i64.const", some value) := (word, next.toNat?) then
      return .instruction (.constI64 value.toUInt64) :: (← wordsOf rest)
    if let ("f64.const", some value) := (word, next.toInt?) then
      return .instruction (.constF64 (Float.ofInt value).toBits) :: (← wordsOf rest)
    if let ("f32.const", some value) := (word, next.toInt?) then
      return .instruction (.constF32 (Float32.ofInt value).toBits) :: (← wordsOf rest)
    if let ("call_indirect", some type) := (word, next.toNat?) then
      return .instruction (.callIndirect type) :: (← wordsOf rest)
    return (← single word) :: (← wordsOf (next :: rest))
  | [word] => return [← single word]
where
  single (word : String) : Except String Word := do
    if let some index := numberAfter "#" word then return .argument (index - 1)
    if let some code := codes[word]? then return .instruction (.plain code)
    if let some code := memoryCodes[word]? then return .instruction (.memory code 0 0)
    throw s!"no WebAssembly instruction: {word}"

def patternOf (text : String) (arity : Nat) : Except String Pattern := do
  let parts := (text.splitOn " ").filter (· != "")
  let words := (← wordsOf parts).toArray
  let gives := !(parts.getLast?.any leavesNothing)
  let named := words.any fun | .argument _ => true | _ => false
  return if named then { words, gives } else .afterArguments arity words gives

end Backend
