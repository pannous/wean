# The parser  

`wap parser/main.wap <file.lean>…` reads Lean files as Lean's own parser does (`lean/src/Lean/Parser/`), grammar extensions included, and prints each file's syntax.  

## What is printed, and compared with Lean  

One line a command, the header first; a tree is written  

- node: `(kind child child …)`, the kind by its full name, `null` for a list, `(kind)` with no children  
- atom: its text as a JSON string: `"def"`  
- identifier: `` `raw text `` as it stands in the file, spaces cannot be in it outside `«»`  
- nothing: `-` (`Syntax.missing`)  

White space and comments are left out, positions too. A file read whole ends with `parsed <n> commands`; an error is `error <line>:<column>: <message>`, the column counted in characters from 0, and exit status 1.  

- `parsed <n>` counts the commands between header and end, `#exit` among them; the answer ends at the first error  
- characters stand raw in atoms and identifiers; several readings of the same length are `(choice …)`  
- a kind declared in the file itself is named as Lean names it, private ones `_private._stdin.0.…`; a second kind of the same name gets `_1`  
- `open … in` and its like are one command with the one after it  
- "unexpected token" is placed right after the last token read  

## How  

- **Grammar is data**: a node for each of Lean's combinators, interpreted by one engine with `Basic.lean`'s meaning (longest match, precedences, positions, tokens). The builtin grammar is taken from Lean's own sources (`@[builtin_…_parser]`), not written again by hand; `syntax`, `notation`, `infix`, `macro` and `declare_syntax_cat` in the file read, and in what it imports, add to it.  
- **What Lean's elaborator would have to decide** (a parser alias defined by a Lean program, a `run_cmd` that adds a token) is refused aloud, with its name; so is a command that both a program of the file (`elab`) and a builtin command for scopes or grammar read.  
- **Lean's own commands with a program of the file** (`@[command_elab …]`, `@[macro …]`, `elab_rules`, `macro_rules (kind := …)` for any tree): the next one whose effect on scopes or grammar the parser would apply itself is refused. That holds for every such command and for those that hold another one (`#guard_msgs in …`); a command is Lean's own if the file does not declare it, whatever its name (`test/parser/test_replaced.sh`).  
- **Only running a Lean program decides** in three files of `tests/elab`, which stay refused: `1039` closes its namespaces by its own `elab "end"`, whose program calls `elabEnd` or not; `frontend_meeting_2022_09_13` adds a parser that is a function on characters (`fn := rawFn …`); `newdo` imports Lake, whose TOML grammar (`Lake/Toml/Grammar.lean`) is made of such functions and is read by quotations in `Lake/Toml/Elab/Value.lean`.  
- **Macros run**: `parser/expand.wap` expands the macros whose text can change the grammar (they add syntax, notation, tokens or a scope); one of these it cannot evaluate is refused, with its place. The others are left as they are read.  
- **Quotations** `` `(kind| …) `` are read by the named parser, whose own tokens hold while it runs.  
- **A parser's name** (there and in `syntax`) means a category, else the parser of the nearest namespace around, else those at the root and in the open namespaces, else an alias. Two are ambiguous. Only a definition whose type is a parser counts, so none with parameters, and a builtin one only where its module is imported. A definition without a type is a parser if its value is `leading_parser …`, or is headed by a parser or a function that makes one.  
- **Namespaces** are those that a `namespace` command, the name of a declaration or an inductive type makes. `open` takes the nearest one around and all in the open ones; names after `hiding` are not looked up there; a name that means none is said on stderr as `note: unknown namespace …`. Those that only Lean's auxiliary definitions make (`f.match_1`) are not known.  
- **Commands that hold a command** (`#guard_msgs in …`, `#time …`): one of Lean's own is taken to elaborate the command it ends with; one that a program of the file elaborates is refused when that command is for scopes or grammar. `with_weak_namespace` changes the namespace for its command and leaves all scopes as they are.  
- **Parsers added by attribute** (`@[term_parser]`, `@[command_parser]` …): the attributes and their categories are taken from Lean's source. An added parser must be described by combinators; one that is a program (`{ fn := … }`) stops the file aloud, with its name.  
- **Kept modules**: what a module adds to the grammar is kept in `data/grammar/<sum of the parser's sources>/`, so an import is read once for each version of the parser.  
