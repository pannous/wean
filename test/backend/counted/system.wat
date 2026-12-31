;; ends with the number of the system it is told it runs on (host/host.c, system_kind)
(module
	(import "env" "memory" (memory 1 65536 shared))
	(import "wean" "system" (func $system (result i64)))
	(import "c" "_exit" (func $exit (param i64)))
	(func (export "_start") (call $exit (call $system))))
