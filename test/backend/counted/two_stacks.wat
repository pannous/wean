;; Two stacks that take turns, ten times each; then it asks for 100 pages of memory more, and ends with 7 if there are none.
(module
	(import "env" "memory" (memory 1 65536 shared))
	(import "wean" "switch" (func $switch (param i64) (result i64)))
	(import "c" "_exit" (func $exit (param i64)))
	(func $spin (param $n i32) (loop $l (br_if $l (local.tee $n (i32.sub (local.get $n) (i32.const 1))))))
	(func (export "_start") (local $i i32)
		(loop $l (call $spin (i32.const 1000)) (drop (call $switch (i64.const 1)))
		  (br_if $l (i32.lt_u (local.tee $i (i32.add (local.get $i) (i32.const 1))) (i32.const 10))))
		(if (i32.eq (memory.grow (i32.const 100)) (i32.const -1)) (then (call $exit (i64.const 7))))
		(call $exit (i64.const 0)))
	(func (export "worker") (loop $l (call $spin (i32.const 1000)) (drop (call $switch (i64.const 0))) (br $l))))
