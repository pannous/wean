namespace Far
scoped notation "far" => 1
def one := 1
end Far
open Far renaming one → other
def far := 3
def g := open Far in far
open Far
def h := far
def far := 1
