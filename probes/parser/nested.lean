#guard_msgs in
notation "foo " x => x
#check foo x
#guard_msgs (drop error) in
syntax "bar " term : term
#check bar x
with_weak_namespace Other
  scoped notation "other" => 1
def other := 1
open Other
#check other
#time open Nat in
notation "timed" => 1
#check timed
