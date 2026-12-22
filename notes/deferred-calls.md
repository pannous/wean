# Deferred calls  

A deferred call holds its temporary typed function, source location and waiting letter bindings. The temporary  
function owns the signature, argument types and provisional result. Resuming the call fills those argument types  
and letter bindings, then asks normal function typing for the settled instance.  

Temporary functions have no body and do not enter the program's instance table. The settled call map relates their  
call keys to the real instances. Generic letter holes belong to individual calls; unknown item types persist across  
uses of their values. These lifetimes share elaboration holes but require different settlement policies.  

Subtype predicates have one hoisted function per subtype word. Runtime checks call that function; kernel entry  
checks its typed instance against the promised condition declaration. Lowering the written predicate, typing its  
instances and checking its kernel declaration are distinct stages over the same predicate.  
