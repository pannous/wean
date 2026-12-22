# wap primer

wap is a data notation and a programming language compiled to WebAssembly GC. A program is a value: its last
expression is the result. Below, a block headed `=> v` evaluates to `v`; a `printed` block shows its output.
Every snippet is run by tests/web/test_primer.rs.

## Data
JSON5-like: quotes, commas and semicolons optional; `//` and `/* */` comments; `name{…}` is a tagged object.
```wap => 30
person = { name: "Ada" age: 30 tags: ["math" "code"] address: {city: "London"} }
person.age
```
```wap => "London"
person = {name: "Ada", address: {city: "London"}}; person.address.city
```

## Numbers
Integers are unbounded, fractions exact, decimals floats (compare with `≈`), `/` never truncates (`/!` floors); `√ ∛ ² π` are operators.
```wap => [1267650600228229401496703205376 yes yes 3.5 3 2]
[2^100, 0.1 + 0.2 ≈ 0.3, 1/3 + 1/6 == 1/2, 7/2, 7/!2, √4]
```
Numbers carry units, converted on arithmetic; `±` is an uncertain value.
```wap => 150min
use units; 2h + 30min
```
```wap => [5.7, 6.3]
use uncertain; x = 6.0 ± 0.3; [x.low, x.high]
```

## Text
`+` joins (numbers too), `\(…)` interpolates, `#t` counts characters, `3 times "ab"` repeats.
```wap => ["abcd" "n=7" 4 "WARP" "ababab" "rp"]
n = 7; ["ab" + "cd", "n=\(n)", #"warp", "warp".upper, 3 times "ab", "warp"#(3…)]
```

## Truth and conditions
`yes`/`no` (true/false); `and or not` (`&& || !` work, `&`/`|` are logical too); only `0`, `no`, `ø` and empty are falsy.
`if` is an expression with `:`, `then`, or braces; `else if` chains; `c ? a : b` works too; `a or b` gives a fallback.
```wap => ["mid" "big" 5 "none"]
x = 5
size = if x > 9 : "big" else if x > 3 : "mid" else "small"
[size, if x > 3 then "big" else "small", if x > 3 then x else 0, "" or "none"]
```
```wap => "three"
switch 3 { 1: "one" 3: "three" default: "many" }
```

## Variables
`=` binds and rebinds; `+= -= *= ++`; `:=` defines a value that recomputes from what it reads (a function of `it`).
```wap => [6, 8]
x = 3; y = x * 2; z := x * 2; x = 4; [y, z]
```

## Lists, ranges, maps
Items separated by spaces or commas; `xs#1` is the first item (`xs[0]` too: brackets count from 0); `#xs` counts;
`a…b` and `a to b` include b, `a..b` excludes it; slices `xs#(2…3)`, `xs#(2…)`.
```wap => [4 3 [1 2 3 4] 10 [1 2]]
xs = [3 1 2]; xs.add(4); [#xs, xs#1, sort xs, sum xs, xs#(2…3)]
```
```wap => [[1, 4, 9], [2, 4, 6], [3], [1, 2, 3]]
[[1 2 3].map(x => x * x), (1…3).map(it * 2), [1 2 3].filter(it > 2), 1..4]
```
`xs where …` keeps the items a condition holds for (`it` is the item), in comprehensions too (or `if`); a function of a
number broadcasts over a list.
```wap => [[3 4] [9 16] [1 4 9]]
square := it * it; [[1 2 3 4] where it > 2, [x² for x in 1…4 where x > 2], square [1 2 3]]
```
```wap => [42, ["ann", "bob"]]
ages = {"ann": 31, "bob": 42}; [ages["bob"], keys ages]
```

## Loops
`for x in …`, `for …` with `it`, `while`; a body follows `:`, braces, or indented lines; `for char in text`.
```wap
for i in 1 to 3 { print i }
for 1…2: print it * 10
for char in "ab": print it
n = 0
while n < 2
	n += 1
print n
```
```printed
1
2
3
10
20
a
b
2
```
```wap => 14
total = 0; for (a, b) in [(1, 2), (3, 4)] { total += a * b }; total
```
A type or class name as the loop variable matches by type: `for int in xs` visits only the ints, named `int` in the
body (with a notice when some items may be skipped); a text needs no `chars()`: `for char in s` visits its characters.
```wap => 4
sum = 0; for int in [1, "a", 3] { sum += int }; sum
```
```wap
for char in "a1b": print char
```
```printed
a
1
b
```

## Functions
`f(x) := …` or `def f(x) = …` or `def f(x) { … }`; `return`; a one-parameter definition may use `it`; calls need no
parentheses (`f 3-1` is `f(3-1)`); lambdas `x => …`, or just `it` where a function is expected (`xs.map(it * 2)`);
functions are values and closures.
```wap => [55 42 7 7]
fib(n) := if n < 2 then n else fib(n - 1) + fib(n - 2)
twice := it * 2
add(a) := b => a + b
apply(f, x) := f(f(x))
[fib 10, twice 21, add(3)(4), apply(x => x + 3, 1)]
```
```wap => yes
infix operator divides(d: int, n: int) := n % d == 0; 3 divides 12
```

## Types and classes
`type(x)`, `x is T` tests (`3 is number`), `x as T` converts; a bare type name is a type value and `==` between
types is exact (`type(3) == int`, `type(3) == number` is `no`); classes declare typed fields or defaults, methods with `:=`, `extends`.
Instances are shared references: `==` compares values, `===` strictly, field by field, `copy(x)` duplicates.
```wap => [class int yes 3 "Rex barks"]
class Animal { name: "?"; speak := "..." }
class Dog extends Animal { speak := name + " barks" }
[type(3), "3" is text, "3" as int, Dog{name: "Rex"}.speak]
```
```wap => [150 no yes]
class Account { owner: text; balance: int }
a = Account("Ada", 100); b = a; b.balance = 150; c = copy(a)
[a.balance, c === a, c == a]
```

## Errors
Errors are values: `error "…"` returns one and `if r failed then …` handles it, no catch needed; a raised error
(`raise`, `1 ÷ 0`, an index out of range) stops the program unless `try … else` or `catch e` handles it; a bare `try`
keeps it as the value, for `failed`.
```wap => ["caught" "bad input" "neg" "divide by zero"]
r = try { [1]#5 } else { "caught" }
check(x) := if x < 0 then raise "bad input" else x
f(x) := if x < 0 then error "neg" else x
s = f(-1)
t = try 10/0
[r, try check(-1) catch e: e.message, if s failed then s.message else s, if t failed then t.message else t]
```

## Effects
The compiler infers what a function does (IO, …); `! Pure` declares none. Effect handlers: `emit word` asks, the
program answers with `on word { … }`.
```wap => 120
price(net) := net * (1 + emit tax_rate)
on tax_rate { 0.2 }
price(100)
```
```wap => ["IO", "Pure"]
say(x) := print x
square(x) := x * x ! Pure
[effects of say, effects of square]
```

## Events and reactive values
`emit name{fields}` fires, `on name { … event … }` handles; `whenever cond { … }` runs when cond becomes true;
`on change expr { … }`.
```wap => [5 2]
alarms = 0; on alarm { alarms += event.level }; emit alarm{level: 2}; emit alarm{level: 3}
t = 20; waves = 0; whenever t > 30 { waves += 1 }; t = 35; t = 36; t = 10; t = 40
[alarms, waves]
```

## Tasks and channels
`go { … }` starts a task, `await` its value; `shared` values; `channel()` with `send`, `close`, `for v in ch`.
```wap => [42 4 6]
job = go { 6 * 7 }
shared count = 0; jobs = []
for k in 1 to 4 { jobs.add(go { count += 1 }) }
await all jobs
ch = channel(); go { for k in 1 to 3 { ch.send(k) }; ch.close() }
received = 0; for v in ch { received += v }
[await job, count, received]
```

## Modules and foreign code
`use math` (also text, list, os, time, json, …) imports a standard module; `import f from "lib"` calls C or Rust.
```wap => [6, yes, 6]
use math; [factorial 3, is_prime 7, gcd(12, 18)]
```
```wap compiles
import cbrt from "m"
cbrt(27.0)
```

## Pages, servers, databases
Tags are values: `tag{attributes children}`, shown as HTML by the CLI and the page; `li all xs` repeats a tag. One source holds the server and its page:
`get`/`post` routes, `route` pages, `server def` functions the page calls. `stored xs: [Class]` is a database table
(SQLite natively, IndexedDB in the browser); `where` filters run as SQL.
```wap => div{h1:"Fruit" ul{li:"apple" li:"pear"}}
fruits = ["apple" "pear"]; div{ h1{"Fruit"} ul{ li all fruits } }
```
```wap compiles
class User { name: text; age: int }
stored users: [User]
if count(users) == 0 { users.add(User("Ann", 31)); users.add(User("Bo", 17)) }
get "/api/users" { users }
post "/api/users" { users.add(User(request.body, 0)); count(users) }
get "/api/users/:id:int" { users#id }
route "/" { div{ h1{ "Adults: " + count(users where age > 18) } } }
```

## Graphics
`paint(pixels or shader, width, height, values)` draws; `shader { … }` holds WGSL that reads `values`.
```wap compiles
rings = shader {
	@fragment fn main(@builtin(position) at: vec4f) -> @location(0) vec4f {
		return vec4f(at.x / values.size, 0.5, 0.5, 1.0);
	}
}
paint(rings, 64, 64, {size: 64})
```

## Laws and tests
`test cond` checks at run time (a script with tests reports them: `✓ 1 test passed`); `law` states a property,
proved with Lean when installed, else checked.
```wap
square(x) := x * x; law square(-x) == square(x); test square(3) == 9; square(3)
```

## Decided differences from other languages
- `7/2` is `3.5` (exact); `0.1+0.2` is a float, `0.1+0.2 ≈ 0.3`, `==` on floats warns; `010` is 10; integers never overflow.
- `xs#1` is the first item, `xs[0]` too; `last(xs)` the last (negative indexes don't wrap).
- `1 == "1"` is `no`: no loose equality; `"0"` is truthy.
- `=` inside an `if`/`while` condition compares; `3 > 2 > 1` chains like math; `-2^2` is `-4`, `2^3^2` is 512.
- `&`/`|` are logical; next to an ungrouped comparison they are an error: group them. Bits: `xor`.
- A newline ends a statement. A braceless argument spans arithmetic: `f 3-1` is `f(3-1)`; `square 3 + square 3` is an
  ambiguity error that offers both readings.
- An ambiguous or unknown construct is a warning or an error with fixes, never a silent guess.
- A free variable that changes after a function's definition must be declared `global` in it; loop variables are
  captured per iteration.
- A script's last value is echoed by `wap file.wap` (as its last line) after its printed output.
