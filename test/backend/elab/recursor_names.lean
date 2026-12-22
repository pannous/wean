/-! Two arguments of one type that differ in a bound name alone: the recursor names each as it was written. -/
inductive T : (Nat → Nat) → Prop
  | a : T (fun x => x) → T (fun z => z) → T id
#check @T.rec
