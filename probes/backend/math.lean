/-! The functions of `math.h` at many places, by their bits: `math.lean`, run natively and as WebAssembly, must agree up
to the last bit, where C's own functions are not exact. -/
def functions : List (String × (Float → Float) × (Float32 → Float32)) := [
  ("exp", Float.exp, Float32.exp), ("exp2", Float.exp2, Float32.exp2), ("log", Float.log, Float32.log),
  ("log2", Float.log2, Float32.log2), ("log10", Float.log10, Float32.log10), ("sin", Float.sin, Float32.sin),
  ("cos", Float.cos, Float32.cos), ("tan", Float.tan, Float32.tan), ("asin", Float.asin, Float32.asin),
  ("acos", Float.acos, Float32.acos), ("atan", Float.atan, Float32.atan), ("sinh", Float.sinh, Float32.sinh),
  ("cosh", Float.cosh, Float32.cosh), ("tanh", Float.tanh, Float32.tanh), ("asinh", Float.asinh, Float32.asinh),
  ("acosh", Float.acosh, Float32.acosh), ("atanh", Float.atanh, Float32.atanh), ("cbrt", Float.cbrt, Float32.cbrt),
  ("round", Float.round, Float32.round)]
def places : List Float := [0, -0.0, 1, -1, 0.5, -0.5, 2, 3, 8, 10, 1000, 0.1, -0.3, 0.9999, 1.0001, 1e-5, 1e-12, 1e-300,
  5e-324, 1e10, 1e22, 1e300, 700, 710, -745, 88.5, 3.14159, 1.5707963267948966, 1/0, -1/0, 0/0, 2.5, -2.5]
def main : IO Unit := do
  for (name, long, short) in functions do
    for x in places do
      IO.println s!"{name} {x.toBits} {(long x).toBits}"
      IO.println s!"{name}f {x.toFloat32.toBits} {(short x.toFloat32).toBits}"
  for x in places do
    for y in places do
      IO.println s!"pow {x.toBits},{y.toBits} {(x.pow y).toBits}"
      IO.println s!"atan2 {x.toBits},{y.toBits} {(x.atan2 y).toBits}"
      IO.println s!"powf {x.toBits},{y.toBits} {(x.toFloat32.pow y.toFloat32).toBits}"
    for y in [0, 1, -1, 70, -70, 2000, -2000, 1074, -1074, 10^12, -10^12] do
      IO.println s!"scale {x.toBits},{y} {(x.scaleB y).toBits}"
    let (f, e) := x.frExp
    IO.println s!"split {x.toBits},{e} {f.toBits}"
