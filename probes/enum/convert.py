import re,glob
ENUMS={
 'json.wap':('JsonForm',{'OBJECT':'Object','LIST':'List','TEXT':'Text','NUMBER':'Number','WORD':'Word'},{'json.wap','export.wap'}),
 'safety':('Safety',{'SAFE':'Safe','PARTIAL':'Partial','UNSAFE':'Unsafe'},None),
 'ck':('ConstantKind',{'AXIOM':'Axiom','DEFINITION':'Definition','THEOREM':'Theorem','OPAQUE':'Opaque','QUOTIENT':'Quotient','INDUCTIVE':'Inductive','CONSTRUCTOR':'Constructor','RECURSOR':'Recursor'},None),
 'np':('NamePart',{'NAME_TEXT':'Text','NAME_NUMBER':'Number'},None),
 'lf':('LevelForm',{'SUCCESSOR':'Successor','MAX':'Max','IMAX':'Imax','PARAMETER':'Parameter'},None),
 'form':('Form',{k:k.capitalize() for k in 'BOUND FREE SORT CONSTANT APPLY LAMBDA PI LET NATURAL STRING PROJECTION MARKED'.split()},None),
 'same':('Sameness',{'FALSE':'Different','TRUE':'Same','UNSETTLED':'Unsettled','CONTINUE':'Moved'},{'check.wap'}),
 'op':('NatOperation',{'ADD':'Add','SUBTRACT':'Subtract','MULTIPLY':'Multiply','POWER':'Power','COMMON_DIVISOR':'CommonDivisor','REMAINDER':'Remainder','DIVIDE':'Divide','EQUAL':'Equal','AT_MOST':'AtMost','BIT_AND':'BitAnd','BIT_OR':'BitOr','BIT_XOR':'BitXor','SHIFT_LEFT':'ShiftLeft','SHIFT_RIGHT':'ShiftRight'},{'check.wap'}),
}
for path in glob.glob('kernel/*.wap')+['test/kernel/recursors.wap']:
    s=open(path).read(); name=path.split('/')[-1]
    for enum,cases,files in ENUMS.values():
        if files and name not in files: continue
        for old,new in cases.items():
            s=re.sub(rf'^{old} := \d+.*\n','',s,flags=re.M)
            s=re.sub(rf'\b{old}\b',f'{enum}.{new}',s)
    open(path,'w').write(s)
