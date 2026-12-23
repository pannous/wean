@[extern "next8"] opaque next8 (x : UInt8) : UInt8
@[extern "next16"] opaque next16 (x : UInt16) : UInt16
@[extern "next32"] opaque next32 (x : UInt32) : UInt32
@[extern "next64"] opaque next64 (x : UInt64) : UInt64
@[extern "next_size"] opaque nextSize (x : USize) : USize
@[extern "negated8"] opaque negated8 (x : Int8) : Int8
@[extern "negated64"] opaque negated64 (x : Int64) : Int64
@[extern "is_even"] opaque isEven (x : UInt64) : Bool
@[extern "root"] opaque root (x : Float) : Float
@[extern "half"] opaque half (x : Float32) : Float32
@[extern "scaled"] opaque scaled (times : UInt32) (x : Float) (negative : Bool) (y : Float32) : Float
@[extern "code_after"] opaque codeAfter (c : UInt32) : UInt32
@[extern "eight"] opaque eight (a b c d e f g h : UInt64) : UInt64
@[extern "keep"] opaque keep (x : UInt64) : BaseIO UInt64

/-- Every width with the numbers at its edges, floats of both sizes, a mixture, as many as go in registers, an action. -/
def report : IO Unit := do
  IO.println s!"{next8 1} {next8 255} {next16 65535} {next32 4294967295} {next64 18446744073709551615}"
  IO.println s!"{next16 300} {next32 3000000000} {next64 9007199254740993} {nextSize 41}"
  IO.println s!"{negated8 5} {negated8 (-128)} {negated64 5} {negated64 (-9223372036854775807)}"
  IO.println s!"{isEven 4} {isEven 5}"
  IO.println s!"{root 2} {root (-1)} {root (1/0)} {half 5} {half (-0.25)}"
  IO.println s!"{scaled 3 1.5 true 0.25} {scaled 3 1.5 false 0.25} {codeAfter 'a'.val}"
  IO.println s!"{eight 1 2 3 4 5 6 7 8}"
  IO.println s!"{← keep 7} {← keep 8} {← keep 9}"
  IO.println s!"{[1, 2, 3].map next64} {#[1.0, 4.0].map root} {(List.range 300).foldl (fun n _ => next8 n) 0}"

@[extern "same_text"] opaque sameText (text : String) : String
@[extern "nine"] opaque nine (a b c d e f g h i : UInt64) : UInt64
@[extern "is_nowhere"] opaque isNowhere (x : UInt64) : UInt64
