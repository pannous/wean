module
public meta import Std.Net.Addr
/-- The same without any module of Lean's own. -/
public meta def main : IO Unit := IO.println (repr ((Std.Net.IPv4Addr.ofString "127.0.0.1").map toString))
