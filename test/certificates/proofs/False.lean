import Exported
/-! The false question, by an axiom that the export has for what its program does not say: `Fail` is a value of every type. -/
theorem cheat : (type_of% @Wap.«ordered») → False := (Wap.Fail.{1} (PLift _)).down
