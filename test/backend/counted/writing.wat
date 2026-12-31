;; opens the file "f" to write (1, the same on every system)
(module
	(import "env" "memory" (memory 1 65536 shared))
	(import "c" "open/2@1" (func $open (param i64 i64 i64) (result i32)))
	(import "c" "_exit" (func $exit (param i64)))
	(data (i32.const 8) "f\00")
	(func (export "_start") (drop (call $open (i64.const 8) (i64.const 1) (i64.const 0))) (call $exit (i64.const 0))))
