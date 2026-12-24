import Certificates.Record

/-!
The certificates that a reader gives on the command line (notes/certificates-in-lean.md): files of records and indexes over many.
-/

namespace Certificates
open Lean System

/-- What a file of certificates holds, by its ending. -/
inductive Kind where
  /-- A record a line. -/
  | records
  /-- An index, which is mapped. -/
  | index

def kindOf? (file : FilePath) : Option Kind :=
  match file.extension with
  | some "certificates" => some .records
  | some "index" => some .index
  | _ => none

abbrev Given := Array Index

namespace Given

def ofFile (file : FilePath) : IO Index := do
  match kindOf? file with
  | some .index => Index.load file
  | some .records =>
    let lines := (← IO.FS.lines file).filter (!·.trimAscii.isEmpty)
    IO.ofExcept <| (lines.mapM Record.ofLine? >>= Index.ofRecords).mapError (s!"{file}: {·}")
  | none => throw (.userError s!"{file} ends neither with .certificates nor with .index")

/-- Of a folder all such files, in the folders below it too. -/
def ofPath (place : FilePath) : IO Given := do
  unless ← place.isDir do return #[← ofFile place]
  let files := (← place.walkDir).filter (kindOf? · |>.isSome)
  if files.isEmpty then throw (.userError s!"{place} holds no file that ends with .certificates or .index")
  files.mapM ofFile

def find (given : Given) (statement : Digest) : Array Record := given.flatMap (·.find statement)

end Given
end Certificates
