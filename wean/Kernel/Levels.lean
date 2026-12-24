import wean.Kernel.Table

/-!
Universe levels as Lean's kernel compares them (lean/src/kernel/level.cpp): two are the same when their normal forms are.
The makers simplify a little, exactly as Lean's do, because the simplified form is what later steps meet.
-/

namespace Kernel
open Lean (Name)

/-- One part of a name; a number sorts before a text. -/
inductive NamePart where
  | number (value : Nat)
  | text (value : String)
  deriving Ord

def nameParts : Name → List NamePart
  | .anonymous => []
  | .str rest word => nameParts rest ++ [.text word]
  | .num rest number => nameParts rest ++ [.number number]

/-- The constructors stand in the order their levels are sorted. -/
inductive Level where
  | zero
  | successor (level : Level)
  | max (left right : Level)
  | imax (left right : Level)
  | parameter (name : Name)
  deriving BEq, Hashable, Inhabited

namespace Level

def one : Level := successor zero

/-- A level is a base, no successor, raised by an offset. -/
def base : Level → Level
  | successor level => level.base
  | level => level

def offset : Level → Nat
  | successor level => level.offset + 1
  | _ => 0

def raised (level : Level) : Nat → Level
  | 0 => level
  | count + 1 => successor (level.raised count)

/-- Whether a level is a number. -/
def isExplicit (level : Level) : Bool := level.base == zero

/-- Whether a level names a parameter. -/
def isOpen : Level → Bool
  | zero => false
  | successor level => level.isOpen
  | max left right | imax left right => left.isOpen || right.isOpen
  | parameter _ => true

def isNotZero : Level → Bool
  | successor _ => true
  | max left right => left.isNotZero || right.isNotZero
  | imax _ right => right.isNotZero
  | zero | parameter _ => false

/-- Whether the level is zero whatever its parameters are. -/
def isZero : Level → Bool
  | zero => true
  | max left right => left.isZero && right.isZero
  | imax _ right => right.isZero
  | successor _ | parameter _ => false

def isSideOf (level : Level) : Level → Bool
  | max left right => left == level || right == level
  | _ => false

/-- The greater of two levels, simplified. -/
def greater (left right : Level) : Level :=
  if left.isExplicit && right.isExplicit then if left.offset ≥ right.offset then left else right
  else if left == right || right == zero || right.isSideOf left then left
  else if left == zero || left.isSideOf right then right
  else if left.base == right.base then if left.offset > right.offset then left else right
  else max left right

/-- The level of a function type from `left` to `right`, simplified. -/
def ofFunction (left right : Level) : Level :=
  if right.isNotZero then greater left right
  else if right == zero || left == zero || left == one then right
  else if left == right then left
  else imax left right

/-! ### Order and normal form -/

partial def isBefore (left right : Level) : Bool :=
  if left == right then false else
  let leftBase := left.base
  let rightBase := right.base
  if leftBase == rightBase then left.offset < right.offset else
  match leftBase, rightBase with
  | parameter one, parameter other => (compare (nameParts one) (nameParts other)).isLT
  | max one more, max other others | imax one more, imax other others =>
    if one == other then more.isBefore others else one.isBefore other
  | _, _ => leftBase.ctorIdx < rightBase.ctorIdx

/-- What a max is the greatest of. -/
def sides : Level → List Level
  | max left right => left.sides ++ right.sides
  | level => [level]

/-- Of the numbers a max starts with only the greatest counts, and not even that one beside a side raised as far. -/
def withoutLesserNumbers (sorted : List Level) : List Level :=
  let (numbers, others) := sorted.span isExplicit
  match numbers.getLast? with
  | none => others
  | some greatest => if others.any (·.offset ≥ greatest.offset) then others else greatest :: others

/-- Of neighbours that differ only in their offset, the greatest. -/
def greatestOfEachBase : List Level → List Level
  | one :: other :: rest =>
    if one.base == other.base then greatestOfEachBase ((if one.offset < other.offset then other else one) :: rest)
    else one :: greatestOfEachBase (other :: rest)
  | few => few
termination_by levels => levels.length

def greatest : List Level → Level
  | [] => zero
  | [level] => level
  | level :: rest => level.greater (greatest rest)

partial def normal (level : Level) : Level :=
  match level.base with
  | imax left right => (ofFunction left.normal right.normal).raised level.offset
  | base@(max ..) =>
    let sorted := (base.sides.flatMap (·.normal.sides)).mergeSort fun one other => !other.isBefore one
    greatest ((greatestOfEachBase (withoutLesserNumbers sorted)).map (·.raised level.offset))
  | _ => level

def same (left right : Level) : Bool := left == right || left.normal == right.normal

partial def isAtLeast (greater lesser : Level) : Bool :=
  let left := greater.normal
  let right := lesser.normal
  left == right || match left, right with
  | _, zero => true
  | _, max one other => left.isAtLeast one && left.isAtLeast other
  | max one other, _ => one.isAtLeast right || other.isAtLeast right || beside left right
  | _, _ => beside left right
where
  /-- The rest of the comparison, once no side of a max on the left decides it. -/
  beside (left right : Level) : Bool :=
    match left, right with
    | _, imax one other => left.isAtLeast one && left.isAtLeast other
    | imax _ other, _ => other.isAtLeast right
    | _, _ =>
      if left.base == right.base || right.base == zero then left.offset ≥ right.offset
      else left.offset == right.offset && left.offset > 0 && left.base.isAtLeast right.base

/-! ### Parameters -/

/-- The level with each parameter replaced by the level given for it. Lean's keeps a max whose sides stay the same
objects, and makes any other by the makers above, which simplify. A parameter of a file is one object everywhere; one the
kernel makes is another object of the same name, and then all is made `anew`. -/
def filled (level : Level) (given : List (Name × Level)) (anew : Bool) : Level :=
  if !level.isOpen then level else
  let rebuilt (make : Level → Level → Level) (left right newLeft newRight : Level) :=
    if !anew && newLeft == left && newRight == right then level else make newLeft newRight
  match level with
  | zero => zero
  | parameter name => (given.lookup name).getD level
  | successor lower => successor (lower.filled given anew)
  | max left right => rebuilt greater left right (left.filled given anew) (right.filled given anew)
  | imax left right => rebuilt ofFunction left right (left.filled given anew) (right.filled given anew)

/-- A parameter that is not among those declared. -/
def undeclared? (level : Level) (declared : List Name) : Option Name :=
  match level with
  | zero => none
  | parameter name => if declared.contains name then none else some name
  | successor level => level.undeclared? declared
  | max left right | imax left right => left.undeclared? declared <|> right.undeclared? declared

end Level

def sameLevels (left right : List Level) : Bool :=
  left.length == right.length && (left.zip right).all fun (one, other) => one.same other

end Kernel
