module
public meta import Lean.Expr
/-- The code of what is imported for the compiler alone is there for a function that is for the compiler too. -/
public meta def main : IO Unit := IO.println (Lean.Expr.instantiate1 (.bvar 0) (.sort .zero)).isSort
