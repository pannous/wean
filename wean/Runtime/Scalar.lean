import wean.Runtime.Instructions

/-!
Numbers of a fixed size. Those of less than 32 bits lie in 32, the rest zero; signed ones have the bits of the
unsigned, so what the sign does not matter for is said once.
-/

namespace Runtime
open Lean

/-- One of Lean's number types: how its functions are named, its bits, and the register it lies in. -/
structure Kind where
  type : Name
  symbol : String
  bits : Nat
  register : String
  signed : Bool

def unsigned (type : Name) (symbol : String) (bits : Nat) (register : String := "i32") : Kind :=
  ⟨type, symbol, bits, register, false⟩
def signed (type : Name) (symbol : String) (bits : Nat) (register : String := "i32") : Kind :=
  ⟨type, symbol, bits, register, true⟩

def kinds : List Kind :=
  [unsigned `UInt8 "uint8" 8, unsigned `UInt16 "uint16" 16, unsigned `UInt32 "uint32" 32, unsigned `USize "usize" 64 "i64",
   unsigned `UInt64 "uint64" 64 "i64",
   signed `Int8 "int8" 8, signed `Int16 "int16" 16, signed `Int32 "int32" 32, signed `ISize "isize" 64 "i64",
   signed `Int64 "int64" 64 "i64"]

namespace Kind

def registerBits (kind : Kind) : Nat := if kind.register == "i64" then 64 else 32

/-- The words with `$` for the register, `%shift` for the bits a shift counts, and `%all` for all bits set. -/
def words (kind : Kind) (text : String) : String :=
  let text := text.replace "%shift" s!"{kind.register}.const {kind.bits - 1}"
  let text := text.replace "%all" s!"{kind.register}.const {2 ^ kind.bits - 1}"
  text.replace "$" (kind.register ++ ".")

/-- Clears the bits above the number's own. -/
def cut (kind : Kind) (text : String) : String :=
  if kind.bits == kind.registerBits then text else text ++ " %all $and"

/-- An argument with its sign spread over the register. -/
def spread (kind : Kind) (argument : String) : String :=
  if kind.signed && kind.bits < kind.registerBits then s!"{argument} $extend{kind.bits}_s" else argument

/-- The functions of one type alone: name, how many arguments, whether it is a comparison, and words. A divisor that
would stop the program is replaced before: zero, and with a sign minus one, whose quotient of the least number does not
exist. -/
def operations (kind : Kind) : List (String × Nat × Bool × String) :=
  let sign := if kind.signed then "s" else "u"
  let (a, b) := (kind.spread "#1", kind.spread "#2")
  let zero := if kind.register == "i64" then "#2 i64.eqz i64.extend_i32_u" else "#2 i32.eqz"
  let differs := "#2 $const 0 $ne"
  [("add", 2, false, kind.cut "#1 #2 $add"), ("sub", 2, false, kind.cut "#1 #2 $sub"),
   ("mul", 2, false, kind.cut "#1 #2 $mul"), ("neg", 1, false, kind.cut "$const 0 #1 $sub"),
   ("complement", 1, false, "#1 %all $xor"),
   ("land", 2, false, "#1 #2 $and"), ("lor", 2, false, "#1 #2 $or"), ("xor", 2, false, "#1 #2 $xor"),
   ("shift_left", 2, false, kind.cut "#1 #2 %shift $and $shl"),
   ("shift_right", 2, false, kind.cut s!"{a} #2 %shift $and $shr_{sign}"),
   ("dec_eq", 2, true, "#1 #2 $eq"),
   ("dec_lt", 2, true, s!"{a} {b} $lt_{sign}"), ("dec_le", 2, true, s!"{a} {b} $le_{sign}")] ++
  if kind.signed then
    let stops := s!"{b} $const 1 $add $const 2 $lt_u"
    let safe := s!"$const 1 {b} {stops} select"
    [("div", 2, false, kind.cut <|
      s!"$const 0 {a} $sub {a} $const 0 {b} $const 0 $ne select {safe} $div_s {b} $const 1 $add $eqz select"),
     ("mod", 2, false, kind.cut s!"{a} {a} {safe} $rem_s {b} $eqz select"),
     ("abs", 1, false, kind.cut s!"$const 0 #1 $sub #1 {a} $const 0 $lt_s select")]
  else
    [("div", 2, false, s!"#1 $const 0 {differs} select #2 {zero} $or $div_u"),
     ("mod", 2, false, s!"#1 #2 {zero} $or $rem_u #1 {differs} select"),
     ("log2", 1, false, s!"$const {kind.registerBits - 1} #1 $const 1 $or $clz $sub")]

/-- Another type's number made of this one's. -/
def conversion (from_ to : Kind) : String :=
  let value := from_.words (from_.spread "#1")
  let sign := if from_.signed then "s" else "u"
  match from_.register, to.register with
  | "i32", "i64" => s!"{value} i64.extend_i32_{sign}"
  | "i64", "i32" => to.words (to.cut s!"{value} i32.wrap_i64")
  | _, _ => if from_.signed || to.bits < from_.bits then to.words (to.cut value) else value

/-- The nearest floating-point number. -/
def toFloat (kind : Kind) (float : String) : String :=
  kind.words (kind.spread "#1") ++ s!" {float}.convert_{kind.register}_{if kind.signed then "s" else "u"}"

/-- What is out of range becomes the nearest number, what is no number zero. -/
def ofFloat (kind : Kind) (float : String) : String :=
  let sign := if kind.signed then "s" else "u"
  let (least, most) : Int × Int :=
    if kind.signed then (-2 ^ (kind.bits - 1), 2 ^ (kind.bits - 1) - 1) else (0, 2 ^ kind.bits - 1)
  let bounded := if kind.bits == kind.registerBits then "#1" else
    s!"#1 {float}.const {least} {float}.max {float}.const {most} {float}.min"
  kind.words (kind.cut s!"{bounded} $trunc_sat_{float}_{sign}")

end Kind

abbrev Command := TSyntax `command

/-- One declaration for each word list. -/
def declarations (list : List (String × List Name × Name × String)) : MacroM Command := do
  let made ← list.mapM fun (name, types, result, words) =>
    let types := types.toArray.map mkIdent
    `(instruction $(mkIdent (.mkSimple ("lean_" ++ name))) : $types* → $(mkIdent result) := $(quote words))
  return ⟨mkNullNode made.toArray⟩

macro "the_functions_of_each_type" : command =>
  declarations <| kinds.flatMap fun kind => kind.operations.map fun (name, count, compares, text) =>
    (s!"{kind.symbol}_{name}", List.replicate count kind.type, if compares then `Bool else kind.type, kind.words text)

macro "the_conversions_between_types" : command =>
  declarations <|
    kinds.flatMap (fun from_ => kinds.filterMap fun to =>
      if from_.symbol == to.symbol || from_.signed != to.signed then none else
      some (s!"{from_.symbol}_to_{to.symbol}", [from_.type], to.type, from_.conversion to)) ++
    kinds.map (fun to =>
      (s!"bool_to_{to.symbol}", [`Bool], to.type, if to.register == "i64" then "i64.extend_i32_u" else "#1"))

macro "the_conversions_of_floats" : command =>
  declarations <|
    [("f64", `Float, "float"), ("f32", `Float32, "float32")].flatMap fun (register, type, symbol) =>
      kinds.flatMap fun kind =>
        [(s!"{kind.symbol}_to_{symbol}", [kind.type], type, kind.toFloat register),
         (s!"{symbol}_to_{kind.symbol}", [type], kind.type, kind.ofFloat register)]

/-- What both floating-point types have. -/
macro "the_functions_of_floats" : command =>
  declarations <|
    [("f64", `Float, "float", `UInt64, "i64", 0x7ff8000000000000), ("f32", `Float32, "float32", `UInt32, "i32", 0x7fc00000)].flatMap
      fun (register, type, symbol, bits, integer, quiet) =>
        (["add", "sub", "mul", "div"].map fun name => (s!"{symbol}_{name}", [type, type], type, s!"{register}.{name}")) ++
        ([("beq", "eq"), ("decLt", "lt"), ("decLe", "le")].map fun (name, word) =>
          (s!"{symbol}_{name}", [type, type], `Bool, s!"{register}.{word}")) ++
        [(s!"{symbol}_negate", [type], type, s!"{register}.neg"),
         (s!"{symbol}_isnan", [type], `Bool, s!"#1 #1 {register}.ne"),
         -- a number minus itself is no number if it is infinite
         (s!"{symbol}_isfinite", [type], `Bool, s!"#1 #1 {register}.sub #1 #1 {register}.sub {register}.eq"),
         (s!"{symbol}_isinf", [type], `Bool,
          s!"#1 #1 {register}.eq #1 #1 {register}.sub #1 #1 {register}.sub {register}.ne i32.and"),
         (s!"{symbol}_of_bits", [bits], type, s!"{register}.reinterpret_{integer}"),
         -- what is no number has one form only
         (s!"{symbol}_to_bits", [type], bits,
          s!"#1 {integer}.reinterpret_{register} {integer}.const {quiet} #1 #1 {register}.eq select")]

the_functions_of_each_type
the_conversions_between_types
the_conversions_of_floats
the_functions_of_floats

instruction lean_float_to_float32 : Float → Float32 := "f32.demote_f64"
instruction lean_float32_to_float : Float32 → Float := "f64.promote_f32"
instruction sqrt : Float → Float := "f64.sqrt"
instruction floor : Float → Float := "f64.floor"
instruction ceil : Float → Float := "f64.ceil"
instruction fabs : Float → Float := "f64.abs"
instruction sqrtf : Float32 → Float32 := "f32.sqrt"
instruction floorf : Float32 → Float32 := "f32.floor"
instruction ceilf : Float32 → Float32 := "f32.ceil"
instruction fabsf : Float32 → Float32 := "f32.abs"

/-- The upper half of a product of two words. -/
instruction productHigh : UInt32 UInt32 → UInt32 :=
  "#1 i64.extend_i32_u #2 i64.extend_i32_u i64.mul i64.const 32 i64.shr_u i32.wrap_i64"

instruction lean_strict_and : Bool Bool → Bool := "i32.and"
instruction lean_strict_or : Bool Bool → Bool := "i32.or"

end Runtime
