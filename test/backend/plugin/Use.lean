import Classic

mark one
mark two
#eval primes
#eval Registry.entries.get
#eval Registry.fibonacci 27
#eval Registry.twice (Registry.adder 3) 4
#eval (List.range 4).map fun n => (Task.spawn fun _ => Registry.fibonacci n.toUInt64 + Registry.sum.toUInt64).get
#eval (Registry.large, Registry.primes.size)
