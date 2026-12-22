namespace Inner
syntax (name := _root_.Outer.mark) "mark" : command
macro (name := _root_.Outer.pair) "pair" : command => `(mark mark)
end Inner
mark
pair
