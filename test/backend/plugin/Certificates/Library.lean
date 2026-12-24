import Shared.Here
@[noinline] def Certificates.taken (n : Nat) : Nat := n + Shared.here
initialize Certificates.found : IO.Ref Nat ← IO.mkRef 3
