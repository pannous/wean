# The wap guide

Learn Wap one small step at a time. Press **try ▶** to run a snippet, then change it.

# Basics

## Hello, world

A program tells the computer what to do. The simplest program is just a value.

```wap => "Hello, 🌍"
"Hello, \:world"
```

`print` shows a line of text.

```wap
print "Hi"
```
```printed
Hi
```

A program can have many lines. The last one is the result.

```wap => 3
print "Hi"
3
```
```printed
Hi
```

A comment is a note for people. The computer skips it.

```wap => 3
3 // a note
```

Wap is great for calculations 
```wap => 3
9 / 3       # a normal division 
10 / 3     # division resulting in a fraction 
10 ÷ 3    # a rounded integer division 
π / 3       # either a float or an exact real number, depending on application 
```


Examples: hello; samples: comments, sample, natural, phrases

## Variables

A variable is a name for a value, so you can use it again.

```wap => 6
x = 2 * 3
x
```

Use the name in a calculation.

```wap => 4
x = 3
x + 1
```

Give it a new value any time.

```wap => 2
x = 1
x = 2
x
```

`+=` adds to it.

```wap => 4
x = 3
x += 1
x
```

Some names, like `pi`, are constants. They never change.

Examples: constants, "changing variables", "counting up and down", "typed variables", "let and var", swap

## Truth

Some questions have a yes-or-no answer.

```wap => yes
3 > 2
```

`==` asks "equal?".

```wap => no
2 == 3
```

### Logic

`and` is yes only if both are yes.

```wap => no
yes and no
```

`not` turns yes into no.

```wap => no
not yes
```

## Conditions

A condition lets the program choose what to do.

`if` runs code only when something is true.

```wap
if 3 > 2 : print "yes"
```
```printed
yes
```

`else` says what to do otherwise.

```wap => "no"
if 1 > 2 then "yes" else "no"
```

Check several things one after another.

```wap => "medium"
x = 5
if x > 9 then "big" else if x > 3 then "medium" else "small"
```

`now` compared with a duration is the time of day, so the answer depends on when you run it.

```wap
if now < 12h : "morning" else "later"
```

Braces hold several lines.

```wap
if 3 > 2 {
	print "yes"
	print "sure"
}
```
```printed
yes
sure
```

Examples: conditions; samples: control_flow, fizzbuzz

## Loops

A loop repeats work, so you write it only once.

Do something repeatedly:
```wap
3 times: print("hi")
```

`for` runs once for each number:

```wap
for i in 1 to 3 { print i }
```
```printed
1
2
3
```

Or once for each item of a list.

```wap
for fruit in ["apple" "pear"] { print fruit }
```
```printed
apple
pear
```

`while` repeats as long as something is true.

```wap => 3
n = 0
while n < 3 { n += 1 }
n
```

Examples: loops; samples: fizzbuzz, sieve, mandelbrot, game_of_life, life_idiomatic, iterators, life_kotlin_ranges

## Functions

A function is a recipe with a name: write it once, use it often.

```wap => 9
def square(x) { x * x }
square(3)
```

Parentheses are optional

```wap => 9
def square(x) { x * x }
square 3
```

A function can take several inputs.

```wap => 5
def plus(a, b) { a + b }
plus(2, 3)
```

`:=` is a shortcut. The input is called `it`.

```wap => 42
twice := it * 2
twice 21
```

Pick a fresh name: type names like `double` and keywords like `fun` are taken.

A function reads the variables around it, but changing one needs `global`.

```wap => 2
score = 1
def bump() { global score; score += 1 }
bump()
score
```

A function can call itself. The Fibonacci sequence starts with 0 and 1; every later number is the sum of the two
before it. Its first ten numbers are 0, 1, 1, 2, 3, 5, 8, 13, 21, and 34.

```wap => 55
def fib(n: int) as int { if n < 2 then n else fib(n - 1) + fib(n - 2) }
fib(10)
```

### Wap reads wap

wap's compiler is itself a wap program, and `parse` lends any program its parser: code becomes a tree to take apart.

```wap => 14
evaluate(n) := match n {
	data($a + $b) => evaluate(a) + evaluate(b)
	data($a * $b) => evaluate(a) * evaluate(b)
	_ => n
}
evaluate(parse("2 + 3 * 4"))
```

Examples: functions, arguments, "polyglot calls"; samples: functions, fibonacci, ackermann, queens, queens_idiomatic, sudoku, block_arguments, y_combinator, code_as_data, warp_reads_warp, list_overloads

## Closures

Closures are anonymous functions, tiny ad-hoc pieces of code without a name, very useful in the comparisons:
```wap => [8, 5, 3, 2, 1]
sort([8 3 1 5 2], {$0 > $1})
```

(Much shorter than `def compare_elements(a,b){return a<b}`)

A closure is a function that remembers the values around it.

```wap => 7
def adder(k) { x => x + k }
add3 = adder(3)
add3(4)
```

Examples: closures

## Errors

Things go wrong sometimes. In wap an error is a value that says what happened.

```wap => divide by zero at playground.warp:1:1
1 / 0
```

`raise` makes your own error.

```wap => boom
raise "boom"
```

A function can also hand an error back as its value. The caller keeps it in an optional place (`number?`) and asks
`failed`: no try, no catch. In a plain variable the error stops the program, as a raised one does.

```wap => negative number!
f(x) := if x < 0 then error "negative number!" else x
r: number? = f(-1) # question mark means the result can be absent or failed.
if not r failed then "all positive" else r
```

A raised error stops the program, even inside `r = 10/0`. A bare `try` keeps it as the value instead, so `failed` works
the same way.

```wap => 1
r = try 10/0
if r failed then 1 else 2
```

When a line could mean two things, wap asks which one you meant.

Some lines work but look like a slip. Then wap prints a warning and goes on. `use strict` at the top of a program
makes warnings stop it, as errors do.

Examples: "welcoming errors", ambiguity; samples: try_catch, try_else, parse_number, raise_error, assertions, try_failed_json, errors

## Modules

A module is a ready-made toolbox. `use` opens it.

```wap => √2
use math
max(√2 arc_cosine(π/4))
```

Examples: "C libraries"; samples: lib, square, main, test_ffi, test_ffi_comprehensive, test_ffi_extended, modules, javascript, agent, csv_report, config_patch, slug_paths, free_slots, ask_claude, packages, c_lines, python_modules, numpy_matrix, rust_crates, regex_and_sha2

# Numbers and text

## Numbers

wap works like a calculator.

```wap => 3
1 + 2
```

Parentheses go first.

```wap => 8
2 * (3 + 1)
```

`/` divides.

```wap => 5/2
10 / 4
```

`^` raises to a power. Numbers never get too big.

```wap => 1267650600228229401496703205376
2 ^ 100
```

Numbers stay exact. Fractions and decimals are exact numbers: no rounding, ever.

```wap => 1/2
1/3 + 1/6
```

```wap => yes
0.1 + 0.2 == 0.3
```

Roots and π are real numbers, and wap keeps them exact too: the square root of 2, squared, is exactly 2.

```wap => 2
√2 * √2
```

Fast numbers (floats) are what the computer's chip calculates with: quick, but rounded. Ask for one with the suffix `f`
or `as float`; compare them with `≈`, not `==`.

```wap => 0.30000000000000004
0.1f + 0.2
```

`mod` gives the remainder.

```wap => 1
7 mod 2
```

Numbers can have units.

```wap => 150min
use units
2h + 30min
```

Complex numbers come with `use complex`: `ⅈ` is the imaginary unit, √-1.

```wap => -5+10i
use complex
(3 + 4ⅈ) * (1 + 2ⅈ)
```

Examples: numbers; samples: simple, factorial, power, gcd, collatz, quadratic, sum, sin, sine, measurements, units_dynamic, dates, bits, complex_numbers, complex_roots

## Text

Text is anything in quotes: a word, a name, a sentence.

```wap => "hello"
"hello"
```

`+` joins texts.

```wap => "abcd"
"ab" + "cd"
```

`.length` counts the letters.

```wap => 5
"wow🤞🏽".length
```

`${…}` puts a value inside a text.

```wap => "1 + 1 = 2"
"1 + 1 = ${1 + 1}"
```

Examples: text; samples: levenshtein, palindrome, word_count, sort_words, word_lengths, replace_word, find_text, levenshtein_idiomatic, calculator, regexes, uniscript_text

# Data

## Lists

A list keeps several values in order, like a shopping list.

```wap => [1, 2, 3]
[1 2 3]
```

`#` counts the items.

```wap => 2
friends = ["Alf", "Bob"]
#friends # the number of friends
```

Until we know what a person is, we can write these guys either as texts, in quotes as above, or as raw data:
`data` keeps the names as they are written, unquoted and not evaluated.

```wap => [Alf, Bob]
friends = data [Alf, Bob]
friends
```

`#1` is the first item.

```wap => "apple"
["apple" "pear"]#1
```

`sum` adds them up.

```wap => 6
sum [1 2 3]
```

`sort` puts them in order.

```wap => [1, 2, 3]
sort [3 1 2]
```

`+=` adds items.

```wap => [1, 2, 3]
xs = [1 2]
xs += [3]
xs
```

Make a new list from another one.

```wap => [1, 4, 9, 16]
[x² for x in 1 2 3 4]
```

With a function, `square [1 2 3 4]` does the same: see "Whole lists at once" below.

`where` keeps only some items.

```wap => [3, 4]
[1 2 3 4] where it > 2
```

`sort` orders the items by its value which may be dynamically computed

```wap => ["fig", "kiwi", "banana"]
sort(["banana" "fig" "kiwi"], {it.length})
```

### Whole lists at once

A function for one number also works on a whole list.

```wap => [1, 4, 9]
square := it * it
square [1 2 3]
```

`map` spells the same out, handy for a function written in place.

```wap => [2, 4, 6]
[1 2 3].map(x => x * 2)
```

Also see [[#Closures]] and [[#GPU]] below.

Examples: lists, broadcasting, "lazy ranges", "linear arrays"; samples: sorting, quicksort, primes, sieve, sorting_idiomatic, dot, typed_lists

## Objects

An object keeps values that belong together, each with a name, like a contact card.

```wap => {name: "Ada", age: 36}
{name: "Ada" age: 36}
```

A dot reads one value.

```wap => "Ada"
ada = {name: "Ada"}
ada.name
```

Change it like a variable.

```wap => 37
ada = {age: 36}
ada.age += 1
ada.age
```

Examples: data; samples: data_structures, json_parser, binary_tree, dijkstra, references, disjoint_groups, ring_log, sorted_leaderboard

## Matching

`match` picks the first case that fits the value. `other` takes the rest.

```wap => "teen"
age = 15
match age { 0 to 12 => "child"; 13 to 19 => "teen"; other => "adult" }
```

A case can list several values, or name a type. Here `day` is today's weekday, Monday … Sunday.

```wap
day = today.weekday
match day { Saturday | Sunday => "weekend"; other => "workday" }
```

A case can also describe the shape of a list or a map, and name its parts.

```wap => 3
match [1, 2] { [a, b] => a + b; other => 0 }
```

Patterns reach into data nested at any depth: `find` collects every match, here the `src` of each image.

```wap => ["logo.png", "cat.jpg"]
page = {logo: {type: "image", src: "logo.png"}, body: [{type: "text"}, {type: "image", src: "cat.jpg"}]}
page find {type: "image", src}
```

Examples: matching; samples: matching, tree_patterns, code_templates, pattern_clauses, pattern_values, text_patterns

## Types and classes

Every value has a type: a number, a text, a list...

```wap => int
type(3)
```

`is` checks the type.

```wap => yes
"3" is text
```

`as` converts to another type.

```wap => 3
"3" as int
```

A class is a blueprint for objects.

```wap => 1
class Point { x: int y: int }
Point{x: 1 y: 2}.x
```

Examples: classes, properties; samples: types, polymorphism, dispatch, reflection, return_polymorphism, return_polymorphism2

## Data and storage

A program forgets its variables when it ends. `stored` keeps one: run this twice and it counts on. The `default` is
only the first run's value.

```wap
stored visits default 0
visits += 1
visits
```

`local` is a small store of named values, kept in the browser.

```wap => "Ada"
use storage
local["name"] = "Ada"
local["name"]
```

`database` holds more: in the browser in IndexedDB, on your computer in a SQLite file beside the program.

```wap => 42
use storage
database["score"] = 42
database["score"]
```

A stored list of a class is a table. `add` saves a row, `where` finds rows.

```wap => "Bo"
class Person{name: text; age: int}
stored people: [Person]
people.add(Person("Bo", 30))
(people where age > 18)#1.name
```

A row is an ordinary object: change a field (`bo.age += 1`) and the table changes with it, no save needed.

Files are written and read by name. In the browser they are kept in the browser's storage, so they are still there after a reload.

```wap => "milk"
write ./shopping.txt "milk"
read ./shopping.txt
```

JSON(5) from elsewhere becomes wap data.

```wap => 36
use json
parse('{"age": 36}')["age"]
```

Examples: data; samples: orm, orm_transaction, orm_units, todo_app, json_parser, store

# Events and tasks

## Values that follow

Like a spreadsheet cell, a value can follow other values.

`=` copies a value once.

```wap => 6
x = 3
y = x * 2
x = 4
y
```

`:=` keeps following.

```wap => 8
x = 3
y := x * 2
x = 4
y
```

`whenever` runs code each time something becomes true.

```wap
x = 1
whenever x > 2 : print "big"
x = 3
```
```printed
big
```

Examples: "derived values", signals, listeners, "signals in lists"; samples: signal_fields

## Events and timers

An event is something that happens: a click, a key, a tick of a clock.

`on` says what to do when it happens. `emit` makes it happen.

```wap
on ping : print "pong"
emit ping
```
```printed
pong
```

Examples: "emit and on", events, timers, animation, mouse, "game of life", "system values", "on exit"; samples: effects, arrow_keys, ticks

## Tasks and channels

Tasks do several things at the same time. 
```wap
go {
	sleep(100ms)
	print "I'm late;)"
}
print("first!")
```

Channels pass messages between programs.

Examples: tasks, channels; samples: async, threads, parallel_let

# Web

## Web pages

A web page is made of tags, written inside `html{…}`.

```wap => <html><p>hello</p></html>
html{ p{ "hello" } }
```

Attributes look like HTML.

```wap => <html><b class="fat">hello</b></html>
html{ b{class:"fat" "hello" } }
```

Tags hold other tags, like a page does.

```wap => <html><h1>Fruit</h1><p>Fresh <b>pears</b> today</p></html>
html{ h1{"Fruit"} p{ "Fresh " b{"pears"} " today" } }
```

A list of values makes a list of tags.

```wap => <html><ul><li>apple</li><li>pear</li></ul></html>
fruits = ["apple" "pear"]
html{ ul{ li all fruits } }
```

`on click { … }` inside a button makes it do something. `local["key"]` remembers a value in the browser.

An id makes an element a name: `who` is the element, `$who` what was typed into it.

```wap
greeting = "Type a name"
html{
	input{ id: "who" }
	button{ on click { greeting = "Hello " + $who } "Greet" }
	p{ greeting }
}
```

### Tags and styles

Tags can be computed from data, and a style sheet and CSS transitions style them.

Examples: markup, styles, transitions; samples: html, html_dsl, hello_div, computed_tags, keyframes, leaving_list

### Events

A click, a key or typed text runs the program's handler, and only what changed is drawn again.

Examples: "element events", "fine updates"; samples: counter, page_elements, page_custom_event, live_region

### Components

A component is a piece of page with its own state.

Examples: components, cleanup, "keyed list"; samples: component_binding, component_totals, keyed_counters

### Forms and routes

Fields bind to variables, a form hands its fields over, and routes give a page several addresses.

Examples: "form binding", routes; samples: form_submit, typed_form, select_binding

## Servers

Routes answer requests. One line is all your first server needs:

```wap
route "/" { "hello" }
```

Instead of text, a route can also answer with HTML:

```wap
route "/" { b{"bold!"} }
```

The parts of the path arrive as arguments of the declared type, so `/square/7` answers 49:

```wap
route "/" {a{href='/square/3' 'try three squared'}}
route "/square/:n:int" { n*n }
```

You can share such an app with one click by pressing <a onclick='()=>deploy("native")'>deploy</a>. 

`wap app.wap` (or `wap serve app.wap`) runs a program with routes as a web server; `wap deploy` puts it on the web.

Examples: forms; samples: server, route_headers, hosting, worker

# Graphics

## Paint

To draw on the canvas 
```wap
use draw
canvas(200, 120)
circle(60, 60, 40, red)
rect(110, 30, 70, 60, blue)
show()
```

```wap
use image
sunset = image(160, 90, (x, y) => rgb(255, 2 * y, 90 + x))
sunset.mirrored.blurred.show()
```

Pictures also load, change: `flipped`, `cropped`, `tinted`, `grayed`, `each_pixel` and save

```wap
use image
photo = image(./samples/graphics/photo.jpg)
postcard = photo.cropped(20, 10, 120, 90).mirrored.tinted(orange, 0.3)
postcard.show()
```

Every pixel at once on the graphics card: [[#Shaders]].

Examples: frames; samples: postcard, paint_text, color_swatches, finger_paint, paint_function, window_size, load_jpeg, load_bmp, make_image, circle, filled_circle, mandelbrot_canvas, particles, pga_visual

## Shaders

A shader is a small program the graphics card (GPU) runs for every pixel at once. `paint` turns a wap function of the pixel's position into a **shader**: it returns the pixel's color as red, green and blue between 0 and 1.

```wap
use math
stripes(x, y) := [sine(x / 4), sine(y / 4), 1]
paint(stripes, 64, 32)
```

You write your shaders in the same language that you write your normal programs. It will be compiled to WGSL for the GPU, the web's shader language, inside `shader { … }`. In there `$name` reads the wap variable `name`.

Examples: shader, "shader mouse"; samples: shader, webgpu, paint_text_gpu, shader_brush, shader_trails, warp_compiled_wgsl_shader, julia, voronoi, sdf_scene, ocean, scene_3d, kaleidoscope, lava_lamp, northern_lights, ringed_planet, manual_3d_object_viewer, gpu_visualizer, aquarium, gaussian_splats, fish, fluid_25d

## GPU

Wap parallelizes bulk operations *automatically*: lists of numbers run as [SIMD](https://en.wikipedia.org/wiki/Single_instruction,_multiple_data) loops, and big computations may move to an accelerator such as the graphics card (GPU), if it is heavy enough to pay for the transfer.

To tune the performance yourself, ask for the GPU explicitly with `@gpu`:

```wap
xs = [1.0, 2.0, 3.0]
total = sum(xs.map(x => sin(x) * exp(x) + cos(x * 3)) @gpu)
```

A heavy `map` over a very long list of floats (sin, exp and the like, from about 300 000 items) runs on the graphics
card by itself, and says so once. The graphics card computes in single precision, so results are approximate by
design: a sum of 40 000 cosines may be off by about 40 000 × 2⁻¹¹. Write `@cpu` before or after a map, or on a
block or function when every digit counts; 
<!-- `@gpu` asks for the graphics card from about 30 000 items. -->

[[#Shaders]] above shows how to draw directly on the GPU.

Examples: "gpu map"; samples: gpu_map, gpu_arrays, gpu_million, gpu_f16, meshlet_grid, million_trees

## Raylib and SDL

Wap calls C libraries directly, so a game library's window is a few `import` lines away: name the functions you use
from [raylib](https://www.raylib.com) or [SDL](https://www.libsdl.org) and call them as wap functions. These open a
window of their own, so they run with the native `wap`, not in this page.

Examples: ; samples: raylib_circle, raylib_mouse_circle, raylib_sleep, sdl_red_square

# Sound

## Sound and music

`use sound` plays notes by name, chords, rhythms and whole songs. A function can also compute the sound itself.

### Notes and chords

A note is its name and octave, `C4` the middle C; `+` sounds notes together as a chord, a list plays them one after another. `chord` and `scale` build them by name.

```wap
use sound
play C4
play(C4+E4+G4, 1s)
play(chord(A3, minor), 1s)
🎶
```

As always, to see everything that a module provides, you can use 
```wap
help(sound)
```

To find gems such as 
```wap
use sound
play(scale(D4, dorian), 150ms) 
```


Examples: melody; samples: music, harmony

### Rhythm

`tempo` sets the beats per minute and `beat` counts in them, so a whole tune changes speed with one line. A `Pattern` writes a rhythm as text, which play plays: `~` is a rest, brackets squeeze notes into one step.

```wap
use sound
tempo = 120
play([C4 E4 G4 E4], beat(1/2))
```

Examples: ; samples: rhythm, sound_patterns

### Songs

A song is several voices at once: `go` plays a part along with the program and `await` waits for it to end. `at` places parts on the beat clock, and `write_midi` saves a song for other music programs.

```wap
use sound
tempo = 100
bass = go { play([C3 G2 A2 F2], beat 1) }
play([E4 D4 C4 D4 E4 E4 E4], beat(1/2))
await bass
```

Examples: ; samples: voices, arrangement, midi

### Computed sound

`play` also takes a function of the time in seconds and plays its values as the sound wave. For long sounds a function can fill a whole block of samples at a time.

```wap
use sound
siren(t: float) := 0.3 * sin(2π * t * (440 + 200 * sin(2π * t)))
play(siren, 2s)
```

Examples: ; samples: siren_sound, hum_blocks, stereo_sound

### Music files

`play` plays a music file in the background. A relative name is relative to the current folder, so the samples name their files from the repository's root, as here. `sample` reads a WAV to play faster, slower, sliced or looped.

```wap
play ./samples/sound/tune.mp3
```

Examples: ; samples: play_mp3, sound_kick_samples

### Effects

Settings are plain assignments that shape every following note: `wave_shape`, the envelope (`attack`, `decay`, `sustain`, `release` in seconds), `loudness`, the filters (`lowpass`, `highpass`, `bandpass` with `resonance`), delay and reverb. A sound is also a value, sent through a chain of effects.

```wap
use sound
wave_shape = "square"
attack = 0.02
release = 0.4
melody([C3 G3 C4], 300ms)
room = bus() |> delay(0.3, 0.5, 1)
osc(C3, 1s) |> room
```

Examples: ; samples: synth, filters, signal_graph, sound_pipes, visualizer, gpu_visualizer_warp, sound_features

# Bigger programs

## Everyday programs

Small programs of the kind people write every week: reports from a CSV or a log, a planner, a todo list on the command
line, a site built from markdown. Each puts the chapters together and runs as it stands.

Examples: "kitchen sink"; samples: todo_cli, settings_cli, invoice_report, inventory_report, checksum_inventory, log_analyzer, url_report, mail_merge, meeting_planner, open_hours, deadlines, recipe_scaler, name_matcher, config_validator, dependency_resolver, comment_board, site_generator

## Advanced

Bigger programs that put the chapters together: a neural net, a ray tracer, a game.

Examples: "kitchen sink"; samples: neural_net, raytracer, snake, test

# Under the hood

## WebAssembly

wap turns wap into WebAssembly, which runs in every browser. Code from Rust or C can be called alike.

Examples: "wasm modules"; samples: wasm_interop, import_compiled, component_reflection

## Laws

A law is a rule that must always hold. wap checks it for you (only if [Lean](https://github.com/leanprover/lean4) is installed.)

```wap => 9
square(x) := x * x
law square(-x) == square(x)
square(3)
```

This way, you can prove that your program always does the correct thing. 

Examples: "kitchen sink"; samples: laws, kitchensink, basic_laws, project_laws


## Wap reads itself

The compiler that runs your program is written in wap and compiles itself. `parse` runs its parser on a text, and
the tree comes back as plain data:

```wap => "(+ 1 (* 2 x))"
shown(code) := if code is key then "(" + code.op + " " + shown(code.key) + " " + shown(code.value) + ")" else text(code)
shown(parse("1 + 2 * x"))
```

Examples: data; samples: self_parser, code_as_data
