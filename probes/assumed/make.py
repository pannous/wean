"""A trial copy of the kernel that takes inductive declarations as the file states them, to debug the checker alone."""
import pathlib, shutil
tree = pathlib.Path(__file__).resolve().parents[2]
here = pathlib.Path(__file__).resolve().parent
for file in (tree/'kernel').glob('*.wap'): shutil.copy(file, here/file.name)
export = (here/'export.wap').read_text()
export = export.replace("declare_inductive(level_parameters, parameters, stated, safety)", "add_stated(types, constructors, recursors)")
export += '''
add_stated(types: list<Json>, constructors: list<Json>, recursors: list<Json>) := {
	for of in types { add_constant(Constant(name_at(of, "name"), INDUCTIVE, names_at(of, "levelParams"), term_at(of, "type"), family: Family(number_at(of, "numParams"), number_at(of, "numIndices"), names_at(of, "ctors"), flag_at(of, "isRec"), flag_at(of, "isReflexive"), number_at(of, "numNested"), names_at(of, "all")))) }
	for of in constructors { add_constant(Constant(name_at(of, "name"), CONSTRUCTOR, names_at(of, "levelParams"), term_at(of, "type"), constructor: Constructor(name_at(of, "induct"), number_at(of, "cidx"), number_at(of, "numParams"), number_at(of, "numFields")))) }
	for of in recursors {
		major = number_at(of, "numParams") + number_at(of, "numMotives") + number_at(of, "numMinors") + number_at(of, "numIndices")
		rules = items_at(of, "rules").map(rule => Rule(name_at(rule, "ctor"), number_at(rule, "nfields"), term_at(rule, "rhs")))
		add_constant(Constant(name_at(of, "name"), RECURSOR, names_at(of, "levelParams"), term_at(of, "type"), recursor: Recursor(major_family(term_at(of, "type"), major), number_at(of, "numParams"), number_at(of, "numIndices"), number_at(of, "numMotives"), number_at(of, "numMinors"), rules, flag_at(of, "k"), names_at(of, "all"))))
	}
}
'''
(here/'export.wap').write_text(export)
