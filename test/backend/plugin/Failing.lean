import Registry

initialize Registry.add "Failing"
initialize throw (IO.userError "this one cannot start")
initialize Registry.add "never"
