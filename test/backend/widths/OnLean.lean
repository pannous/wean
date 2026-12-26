import Lean
import Loaded

def onLean : List String → IO Unit := answer (toString (powers.map (Lean.mkNatLit ·)))
