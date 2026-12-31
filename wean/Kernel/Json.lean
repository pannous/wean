/-!
JSON, strictly and fast enough for export files of millions of lines: what is no JSON is refused with its place. Numbers
have no sign and no fraction, as an export file has none.
-/

namespace Kernel

inductive Json where
  | object (fields : List (String × Json))
  | list (items : List Json)
  | text (value : String)
  | number (value : Nat)
  | truth (value : Bool)
  | null
  deriving Inhabited

namespace Json

/-- Reads the bytes from a place on, which it moves. -/
abbrev Reader := ReaderT ByteArray (EStateM String Nat)

/-- The characters that a letter after a backslash spells. -/
def escapes : List (Char × Char) :=
  [('n', '\n'), ('r', '\r'), ('t', '\t'), ('b', '\x08'), ('f', '\x0c'), ('"', '"'), ('\\', '\\'), ('/', '/')]
/-- UTF-16 halves of characters: first ones from here on, then second ones. -/
def firstHalf := 0xD800
def secondHalf := 0xDC00
def lastHalf := 0xDFFF
/-- The first character that is spelt by two halves. -/
def firstOfHalves := 0x10000
/-- What a half alone reads as. -/
def replacement := '\uFFFD'
def leastPrintable : UInt8 := 32

@[inline] def isByte (byte : UInt8) (character : Char) : Bool := byte == character.toUInt8

/-- The byte at the reader's place, 0 at the end. -/
@[inline] def here : Reader UInt8 := do
  let place ← get
  let source ← read
  return if h : place < source.size then source[place] else 0
@[inline] def advance (count := 1) : Reader Unit := modify (· + count)

def broken (expected : String) : Reader α := do throw s!"no JSON at byte {← get}: {expected} expected"

partial def skipBlanks : Reader Unit := do
  let byte ← here
  if isByte byte ' ' || isByte byte '\t' || isByte byte '\r' || isByte byte '\n' then
    advance
    skipBlanks

/-- Passes over the character if it is the next one. -/
def passes (character : Char) : Reader Bool := do
  skipBlanks
  if isByte (← here) character then
    advance
    return true
  return false
def expect (character : Char) (what : String) : Reader Unit := do
  unless ← passes character do broken what

/-- Passes over the word if it stands here. -/
def passesWord (word : String) : Reader Bool := do
  let place ← get
  let bytes := word.toUTF8
  if (← read).extract place (place + bytes.size) == bytes then
    advance bytes.size
    return true
  return false

def isDigit (byte : UInt8) : Bool := '0'.toUInt8 ≤ byte && byte ≤ '9'.toUInt8
def digit (byte : UInt8) : Nat := (byte - '0'.toUInt8).toNat

partial def numberFrom (value : Nat) : Reader Nat := do
  let byte ← here
  unless isDigit byte do return value
  advance
  numberFrom (value * 10 + digit byte)

/-- Nothing follows a zero that leads. -/
def natural : Reader Nat := do
  unless isByte (← here) '0' do return ← numberFrom 0
  advance
  if isDigit (← here) then broken "a number without a zero before it"
  return 0

def hexadecimal : Reader Nat :=
  Nat.foldM 4 (init := 0) fun _ _ value => do
    let byte ← here
    let small := (Char.ofNat byte.toNat).toLower
    unless isDigit byte || ('a' ≤ small && small ≤ 'f') do broken "a hexadecimal digit"
    advance
    return value * 16 + (if isDigit byte then digit byte else small.toNat - 'a'.toNat + 10)

/-- A pair of halves spells a character beyond the first 65536; a half alone reads as `replacement`. -/
def joinedHalf (first : Nat) : Reader Char := do
  let place ← get
  if first < secondHalf && (← passesWord "\\u") then
    let second ← tryCatch hexadecimal fun _ => return 0
    if secondHalf ≤ second && second ≤ lastHalf then
      return .ofNat (firstOfHalves + (first - firstHalf) * 2 ^ 10 + (second - secondHalf))
  set place
  return replacement

/-- The character spelt after a backslash. -/
def escaped : Reader Char := do
  let mark ← here
  advance
  if isByte mark 'u' then
    let point ← hexadecimal
    return ← if firstHalf ≤ point && point ≤ lastHalf then joinedHalf point else return .ofNat point
  match escapes.find? (isByte mark ·.1) with
  | some (_, character) => return character
  | none => broken "an escape"

/-- The text up to its closing quote, `read` of it already; from `start` on it stands as it is written. -/
partial def textFrom (start : Nat) (before : String) : Reader String := do
  let byte ← here
  let place ← get
  let upToHere : Reader String := do
    let some written := String.fromUTF8? ((← read).extract start place) | broken "a text in UTF-8"
    return before ++ written
  if isByte byte '"' then
    advance
    upToHere
  else if isByte byte '\\' then
    let before ← upToHere
    advance
    let character ← escaped
    textFrom (← get) (before.push character)
  else if byte < leastPrintable then broken "the text's end"
  else
    advance
    textFrom start before

def quoted : Reader String := do
  expect '"' "a text"
  textFrom (← get) ""

mutual

partial def value : Reader Json := do
  skipBlanks
  let first ← here
  if isByte first '{' then
    advance
    if ← passes '}' then return object []
    fieldsFrom []
  else if isByte first '[' then
    advance
    if ← passes ']' then return list []
    itemsFrom []
  else if isByte first '"' then return text (← quoted)
  else if isDigit first then return number (← natural)
  else if ← passesWord "true" then return truth true
  else if ← passesWord "false" then return truth false
  else if ← passesWord "null" then return null
  else broken "a value, and numbers without sign or fraction,"

/-- The object's fields from here on, those before it in reverse. -/
partial def fieldsFrom (before : List (String × Json)) : Reader Json := do
  let key ← quoted
  if before.any (·.1 == key) then broken s!"another key than {key} again"
  expect ':' "a colon"
  let fields := (key, ← value) :: before
  if ← passes ',' then fieldsFrom fields
  else
    expect '}' "a comma or the end"
    return object fields.reverse

partial def itemsFrom (before : List Json) : Reader Json := do
  let items := (← value) :: before
  if ← passes ',' then itemsFrom items
  else
    expect ']' "a comma or the end"
    return list items.reverse

end

/-- What the line holds, whole. -/
def ofLine (line : String) : Except String Json :=
  let whole : Reader Json := do
    let made ← value
    skipBlanks
    if (← get) < (← read).size then broken "the end"
    return made
  match whole.run line.toUTF8 |>.run 0 with
  | .ok made _ => .ok made
  | .error why _ => .error why

end Json

end Kernel
