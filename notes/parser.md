# The parser  

`wap parser/main.wap <file.lean>…` reads Lean files as Lean's own parser does (`lean/src/Lean/Parser/`), grammar extensions included, and prints each file's syntax.  

## What is printed, and compared with Lean  

One line a command, the header first; a tree is written  

- node: `(kind child child …)`, the kind by its full name, `null` for a list, `(kind)` with no children  
- atom: its text as a JSON string: `"def"`  
- identifier: `` `raw text `` as it stands in the file, spaces cannot be in it outside `«»`  
- nothing: `-` (`Syntax.missing`)  

White space and comments are left out, positions too. A file read whole ends with `parsed <n> commands`; an error is `error <line>:<column>: <message>`, the column counted in characters from 0, and exit status 1.  

## How  

- **Grammar is data**: a node for each of Lean's combinators, interpreted by one engine with `Basic.lean`'s meaning (longest match, precedences, positions, tokens). The builtin grammar is taken from Lean's own sources (`@[builtin_…_parser]`), not written again by hand; `syntax`, `notation`, `infix`, `macro` and `declare_syntax_cat` in the file read, and in what it imports, add to it.  
- **What Lean's elaborator would have to decide** (a parser alias defined by a Lean program, a `run_cmd` that adds a token) is refused aloud, with its name.  
