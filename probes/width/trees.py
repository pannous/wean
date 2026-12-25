"""Trees of objects as wean's heap has them (a header of 8 bytes, two pointers), built, counted up and summed in three widths.
trees.py <folder>: writes narrow.wat (32-bit addresses), wide.wat (64), packed.wat (64-bit addresses, pointers kept in 4 bytes as address / 4,
whose last bit stays free for small numbers: 16 GB)."""
import sys
from string import Template

BODY = Template("""(module
  (memory $index 1024 $most shared)
  (global $$top (mut $A) ($A.const 65536))
  (func $$make (param $$depth i32) (result $A) (local $$x $A)
    (local.set $$x (global.get $$top))
    (global.set $$top ($A.add (local.get $$x) ($A.const $bytes)))
    ($A.lt_u (global.get $$top) ($A.mul ($A.$size) ($A.const 65536)))
    (if (then) (else (drop (memory.grow ($A.const 1024)))))
    (i32.store (local.get $$x) (i32.const 1))
    (i32.store offset=4 (local.get $$x) (i32.const 7))
    (if (local.get $$depth) (then
      ($store offset=8 (local.get $$x) $before(call $$make (i32.sub (local.get $$depth) (i32.const 1)))$after)
      ($store offset=$second (local.get $$x) $before(call $$make (i32.sub (local.get $$depth) (i32.const 1)))$after)))
    (local.get $$x))
  (func $$sum (param $$x $A) (result i32) (local $$left $A)
    (i32.store (local.get $$x) (i32.add (i32.load (local.get $$x)) (i32.const 1)))
    (local.set $$left $open($load offset=8 (local.get $$x))$close)
    (if (result i32) ($A.eqz (local.get $$left)) (then (i32.load offset=4 (local.get $$x)))
      (else (i32.add (i32.load offset=4 (local.get $$x)) (i32.add (call $$sum (local.get $$left)) (call $$sum $open($load offset=$second (local.get $$x))$close))))))
  (func (export "run") (param $$depth i32) (param $$times i32) (result i32) (local $$tree $A) (local $$all i32)
    (local.set $$tree (call $$make (local.get $$depth)))
    (loop $$again
      (local.set $$all (i32.add (local.get $$all) (call $$sum (local.get $$tree))))
      (br_if $$again (local.tee $$times (i32.sub (local.get $$times) (i32.const 1)))))
    (local.get $$all)))
""")
WIDTHS = {
    "narrow": dict(A="i32", index="", most=65536, bytes=16, second=12, store="i32.store", load="i32.load", before="", after="", open="", close=""),
    "wide": dict(A="i64", index="i64", most=262144, bytes=24, second=16, store="i64.store", load="i64.load", before="", after="", open="", close=""),
    "packed": dict(A="i64", index="i64", most=262144, bytes=16, second=12, store="i32.store", load="i64.load32_u",
                   before="(i32.wrap_i64 (i64.shr_u ", after=" (i64.const 2)))", open="(i64.shl ", close=" (i64.const 2))"),
}
for name, width in WIDTHS.items():
    with open(f"{sys.argv[1]}/{name}.wat", "w") as file:
        file.write(BODY.substitute(width, size="const 0) (memory.size").replace(f"({width['A']}.const 0) (memory.size)", "(memory.size)"))
