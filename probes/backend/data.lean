import Lean
open Lean
set_option trace.compiler.ir.result true in
def f (e : @& Expr) : UInt64 := e.data
set_option trace.compiler.ir.result true in
def g (e : @& Expr) : Nat := e.ctorIdx
