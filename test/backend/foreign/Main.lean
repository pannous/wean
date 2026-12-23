import Numbers

def main : List String → IO Unit
  | ["text"] => IO.println (sameText "a")
  | ["nine"] => IO.println (toString (nine 1 2 3 4 5 6 7 8 9))
  | _ => report
