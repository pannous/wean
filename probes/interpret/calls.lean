/-! Interpreted code alone: calls, numbers, constructors, cases, closures, join points. -/
def fib : Nat → Nat
  | 0 => 0
  | 1 => 1
  | n + 2 => fib n + fib (n + 1)
inductive Tree where
  | leaf
  | node (left : Tree) (key : Nat) (right : Tree)
def Tree.insert (key : Nat) : Tree → Tree
  | leaf => node leaf key leaf
  | node left other right =>
    if key < other then node (left.insert key) other right
    else if other < key then node left other (right.insert key)
    else node left other right
def Tree.sum : Tree → Nat
  | leaf => 0
  | node left key right => left.sum + key + right.sum
def grown (count : Nat) : Tree := Id.run do
  let mut tree := Tree.leaf
  let mut key := 1
  for _ in [0:count] do
    key := (key * 1103515245 + 12345) % 1000003
    tree := tree.insert key
  return tree
def twice (f : Nat → Nat) (x : Nat) : Nat := f (f x)
def climbed (count : Nat) : Nat := count.fold (fun i _ sum => twice (· + i) sum % 1000007) 0
#eval fib 30
#eval (grown 100000).sum
#eval climbed 2000000
