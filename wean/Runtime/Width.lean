import wean.Backend.Layout

/-!
For which addresses the runtime is compiled. `scripts/runtime.sh` compiles this file with the width that it is given in the place of
`wide`; all others are the same for both.
-/

namespace Runtime

@[inline] def width : Backend.Width := .wide

@[inline] instance : Backend.Target := ⟨width⟩

/-- The first of two things with narrow addresses, the second with wide ones. The other is not compiled, for the two may be of
different types. -/
macro "by_width " narrow:term:max ppSpace wide:term:max : term =>
  match width with
  | .narrow => return narrow
  | .wide => return wide

end Runtime
