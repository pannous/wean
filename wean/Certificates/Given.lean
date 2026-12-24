import Certificates.Record

/-!
The certificates that a reader gives on the command line (notes/certificates-in-lean.md): files of records and indexes over many,
and whose word each of them is (notes/benevolent-trust.md).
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

/-- Whose word a certificate is. -/
inductive Voucher where
  /-- The holder of wean's private key. -/
  | wean
  /-- The reader, who wrote it here and has not signed it. -/
  | own
  /-- Anyone, by the key that is public. -/
  | benevolent
  deriving BEq, Inhabited

namespace Voucher

/-- The first of them that vouches for a statement is the one that counts. -/
def all : List Voucher := [.wean, .own, .benevolent]
def signers : List Voucher := [.wean, .benevolent]

/-- The last part of the name of an axiom that stands for a certificate, so that every reader of the module sees it. -/
def part : Voucher → String
  | .wean => "wean"
  | .own => "unsigned"
  | .benevolent => "benevolent"

def says : Voucher → String
  | .wean => "signed by wean with its private key"
  | .own => "from the reader's own certificates, which nobody signed"
  | .benevolent => "signed with the benevolent key, which is public"

/-- How many proofs rest on whose word. -/
def wordsOf (taken : Array Voucher) : String :=
  ", ".intercalate <| all.filterMap fun voucher =>
    let count := taken.count voucher
    if count == 0 then none else some s!"{count} of them {voucher.says}"

/-- As `scripts/certificates.sh` names it. -/
def signature (signer : Voucher) (file : FilePath) : FilePath :=
  file.addExtension (if signer == .wean then "sig" else s!"{signer.part}.sig")

/-- Those whose signature is beside a file, whether it holds or not. -/
def signersOf (file : FilePath) : IO (List Voucher) := signers.filterM (·.signature file |>.pathExists)

/-- The public halves of the keys. -/
def ALLOWED_SIGNERS := include_str "../../probes/certificates/allowed_signers"
/-- Of a signer, a signature and a file. The keys come by the standard input, which leaves nothing behind. -/
def VERIFY := "exec 3<&0; exec ssh-keygen -Y verify -q -f /dev/fd/3 -I \"$1\" -n \"$1-certificate\" -s \"$2\" <\"$3\""
/-- What a shell answers if there is no such program. -/
def NOT_FOUND : UInt32 := 127

/-- Fails if the signature does not hold, or if nobody can say so. -/
def assertSigned (file : FilePath) (signer : Voucher) : IO Unit := do
  let signature := signer.signature file
  let { exitCode, stderr, .. } ← IO.Process.output
    { cmd := "/bin/sh", args := #["-c", VERIFY, "sh", signer.part, signature.toString, file.toString] } ALLOWED_SIGNERS
  if exitCode == NOT_FOUND then throw (.userError s!"{signature} cannot be checked: there is no ssh-keygen")
  if exitCode != 0 then throw (.userError s!"{signature} does not hold: {stderr.trimAscii}")

/-- Whose word a file is. Each signature that is there has to hold, also one that is not asked for. -/
def ofFile (file : FilePath) (isOwn takesBenevolent : Bool) : IO Voucher := do
  let signers ← signersOf file
  signers.forM (assertSigned file)
  if signers.contains .wean then return .wean
  if signers.contains .benevolent then
    if takesBenevolent then return .benevolent
    throw (.userError s!"{file} is only {Voucher.benevolent.says}; --benevolent takes it")
  if isOwn then return .own
  throw (.userError s!"{file} has no signature; --own-certificates takes what you have written yourself")

end Voucher

abbrev Given := Array (Voucher × Index)

namespace Given

def ofFile (file : FilePath) : IO Index := do
  match kindOf? file with
  | some .index => Index.load file
  | some .records =>
    let lines := (← IO.FS.lines file).filter (!·.trimAscii.isEmpty)
    IO.ofExcept <| (lines.mapM Record.ofLine? >>= Index.ofRecords).mapError (s!"{file}: {·}")
  | none => throw (.userError s!"{file} ends neither with .certificates nor with .index")

/-- Of a folder all such files, in the folders below it too. -/
def ofPath (isOwn takesBenevolent : Bool) (place : FilePath) : IO Given := do
  -- an index is mapped as it is: nothing of it is read before its signature holds
  let vouched file := return (← Voucher.ofFile file isOwn takesBenevolent, ← ofFile file)
  unless ← place.isDir do return #[← vouched place]
  let files := (← place.walkDir).filter (kindOf? · |>.isSome)
  if files.isEmpty then throw (.userError s!"{place} holds no file that ends with .certificates or .index")
  files.mapM vouched

/-- By whose word they are, and of the same word first what rests on the fewest axioms: a statement may have several proofs. -/
def find (given : Given) (statement : Digest) : Array (Voucher × Record) :=
  Voucher.all.toArray.flatMap fun voucher => given.flatMap fun (its, index) =>
    if its == voucher then ((index.find statement).insertionSort (·.axioms.size < ·.axioms.size)).map (voucher, ·) else #[]

/-- Fails if records cannot be added to a file, which may not be there. -/
def assertWritable (file : FilePath) : IO Unit := do
  unless kindOf? file matches some .records do throw (.userError s!"{file} does not end with .certificates")
  unless (← Voucher.signersOf file).isEmpty do throw (.userError s!"{file} is signed: with more records its signature would not hold")

end Given
end Certificates
