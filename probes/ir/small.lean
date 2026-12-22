abbrev Address := USize
@[extern wasm inline "i32.load"] opaque load (address : Address) : BaseIO UInt32
@[extern wasm inline "i32.store"] opaque store (address : Address) (value : UInt32) : BaseIO Unit
def headerBytes : USize := 8
@[inline] def countAt : USize := 4
def up (x : Address) : BaseIO Unit := do
  if x &&& 1 == 0 then
    let n ← load (x + headerBytes + countAt)
    if n != 0 then store x (n + 1)
partial def walk (x : Address) (sum : UInt32) : BaseIO UInt32 := do
  if x == 0 then return sum
  walk (← load x).toUSize (sum + 1)
@[export lean_test] def both (x : Address) : BaseIO Address := do
  up x
  let n ← walk x 0
  return n.toUSize
