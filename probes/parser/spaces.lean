namespace Nat
open Nat List Array Option String
open Nat List Array Option String
open Nat List Array Option String
end Nat
namespace Far
scoped notation "far" => 1
end Far
namespace Near.Far
def inside := 0
end Near.Far
namespace Kind
inductive Far | one
end Kind
namespace Near
open Far
def far := 1
end Near
namespace Kind
open Far
def far := 1
end Kind
section
open Far renaming inside → other
end
section
open Near.Far renaming inside → other
def far := 2
end
open Far hiding inside
def far := 3
