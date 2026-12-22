prelude
/-- a doc -/
inductive N : Type where
  | zero : N
  | succ (n : N) : N

namespace N
def add (a b : N) : N :=
  match b with
  | zero => a
  | succ b => succ (add a b)
theorem t (a : N) : a = a := by
  intro x
  exact rfl
end N
