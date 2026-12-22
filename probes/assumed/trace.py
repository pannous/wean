import pathlib
p=pathlib.Path(__file__).parent
s=(p/'export.wap').read_text()
s=s.replace("	forget_terms(made)\n","	print \"  steps ${checker.steps} terms ${#terms.kinds} from ${made}\"\n	forget_terms(made)\n	print \"  forgotten\"\n")
(p/'export.wap').write_text(s)
s=(p/'check.wap').read_text()
s=s.replace("	if checker.depth > DEEPEST","	if checker.steps % 200 == 0 { print \"    step ${checker.steps} depth ${checker.depth}\" }\n	if checker.depth > DEEPEST")
(p/'check.wap').write_text(s)
