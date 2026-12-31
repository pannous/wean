;; asks for more than to read files: who its process is
(module
	(import "env" "memory" (memory 1 65536 shared))
	(import "c" "getpid" (func $getpid (result i64)))
	(import "c" "_exit" (func $exit (param i64)))
	(func (export "_start") (drop (call $getpid)) (call $exit (i64.const 0))))
