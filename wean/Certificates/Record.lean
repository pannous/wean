import Lean.Data.Json
import Certificates.Fingerprint

/-!
Certificates as they stand in files (notes/certificates.md): a record a line.
-/

namespace Certificates
open Lean

def RECORD_FORMAT : Nat := 1

structure Axiom where
  name : Name
  fingerprint : String
  deriving ToJson, FromJson, BEq

structure Checker where
  name : String
  lean : String
  deriving ToJson, FromJson, BEq, Inhabited

structure Record where
  format : Nat := RECORD_FORMAT
  statement : String
  axioms : Array Axiom
  checkers : Array Checker
  /-- The certificates that the proof itself was built on, by their fingerprints. -/
  uses : Array String := #[]
  deriving ToJson, FromJson

def Checker.toText (checker : Checker) : String := s!"{checker.name} with Lean {checker.lean}"

/-- Lines by the fingerprint of their statement: a record is read when it is asked for. -/
abbrev Records := Std.HashMap String (List String)

/-- What stands in the text for the field, if that is a text without escapes. -/
def fieldOf (field line : String) : Option String :=
  match line.splitOn s!"\"{field}\"" with
  | _ :: rest :: _ => match rest.splitOn "\"" with
    | colon :: value :: _ => if colon.trimAscii == ":" then some value else none
    | _ => none
  | _ => none

def Records.addFile (records : Records) (file : System.FilePath) : IO Records := do
  let mut records := records
  let mut place := 0
  for line in ← IO.FS.lines file do
    place := place + 1
    if line.trimAscii.isEmpty then continue
    let some statement := fieldOf "statement" line | throw (.userError s!"{file}:{place}: no certificate")
    records := records.alter statement fun before => some (line :: before.getD [])
  return records

/-- Files of records in a folder have this ending. -/
def ENDING := "certificates"

def Records.read (place : System.FilePath) : IO Records := do
  if ← place.isDir then
    let files := (← place.walkDir).filter (·.extension == some ENDING)
    if files.isEmpty then throw (.userError s!"{place}: no file with the ending .{ENDING}")
    files.foldlM Records.addFile {}
  else Records.addFile {} place

/-- All records of a statement; a line that is no record, or of a format that is not known, is an error. -/
def Records.of (records : Records) (statement : String) : Except String (List Record) := do
  let found ← (records.getD statement []).mapM fun line => do
    let json ← Json.parse line
    let format ← json.getObjValAs? Nat "format"
    unless format == RECORD_FORMAT do throw s!"a certificate of the format {format}, and {RECORD_FORMAT} is known"
    let json := if (json.getObjVal? "uses").isOk then json else json.setObjVal! "uses" (.arr #[])
    fromJson? json
  return found.filter (·.statement == statement)

end Certificates
