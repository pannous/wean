import Lean
/-! Lean's module files read: `region <module>…` prints what each part of a module holds. -/
open Lean

def summary (data : ModuleData) : String :=
  let sum := data.constants.foldl (init := (7 : UInt64)) fun sum info =>
    let value := match info.value? (allowOpaque := true) with | some value => value.replace (fun _ => none) |>.hash | none => 3
    mixHash (mixHash sum info.name.hash) (mixHash info.type.hash value)
  let entries := data.entries.map fun (name, entries) => s!"{name} {entries.size}"
  s!"{data.isModule} {data.imports.map (·.module)} {data.constNames.size} constants {sum}\n{entries}"

unsafe def main (names : List String) : IO Unit := do
  let path := (← IO.getEnv "LEAN_LIB").getD "/Users/me/.elan/toolchains/leanprover--lean4---v4.34.1/lib/lean"
  for name in names do
    let base : System.FilePath := path ++ "/" ++ name.replace "." "/" ++ ".olean"
    let mut regions := #[]
    for file in #[base, base.addExtension "server", base.addExtension "private"] do
      if ← file.pathExists then
        let (data, region) ← CompactedRegion.read (α := ModuleData) file regions
        regions := regions.push region
        IO.println s!"{file}\n{summary data}"
        if file == base then
          for info in data.constants.toSubarray 0 40 do IO.println s!"{info.name} {info.levelParams} : {info.type}"
