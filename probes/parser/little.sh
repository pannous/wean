#!/bin/bash
# the little grammar on a few terms, right and wrong
cd "$(dirname "$0")/../.." && wap probes/parser/little.wap 'f x (1 + 2 * y) + 3 * 4' 'fun x y => x + y' '[1, a b, $x, $[$y],*, $xs,*, $z:ident,]' '(1 + ' 'f )' '(1 + %)' '1 + 2 + 3' 2>&1 | cut -c1-600
