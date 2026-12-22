"""A trial copy of the kernel that takes inductive declarations as the file states them, to debug the checker alone."""
import pathlib, shutil
tree = pathlib.Path(__file__).resolve().parents[2]
here = pathlib.Path(__file__).resolve().parent
for file in (tree/'kernel').glob('*.wap'): shutil.copy(file, here/file.name)
export = (here/'export.wap').read_text()
export = export.replace("declare_inductive(level_parameters, parameters, stated, safety)", "add_stated(types, constructors, recursors)")
export += '''
add_stated(types: list<Json>, constructors: list<Json>, recursors: list<Json>) := {
	for one in types { add_constant(Constant(name_at(one, "name"), INDUCTIVE, names_at(one, "levelParams"), term_at(one, "type"), family: Family(number_at(one, "numParams"), number_at(one, "numIndices"), names_at(one, "ctors"), flag_at(one, "isRec"), flag_at(one, "isReflexive"), number_at(one, "numNested"), names_at(one, "all")))) }
	for one in constructors { add_constant(Constant(name_at(one, "name"), CONSTRUCTOR, names_at(one, "levelParams"), term_at(one, "type"), constructor: Constructor(name_at(one, "induct"), number_at(one, "cidx"), number_at(one, "numParams"), number_at(one, "numFields")))) }
	for one in recursors {
		major = number_at(one, "numParams") + number_at(one, "numMotives") + number_at(one, "numMinors") + number_at(one, "numIndices")
		rules = items_at(one, "rules").map(rule => Rule(name_at(rule, "ctor"), number_at(rule, "nfields"), term_at(rule, "rhs")))
		add_constant(Constant(name_at(one, "name"), RECURSOR, names_at(one, "levelParams"), term_at(one, "type"), recursor: Recursor(major_family(term_at(one, "type"), major), number_at(one, "numParams"), number_at(one, "numIndices"), number_at(one, "numMotives"), number_at(one, "numMinors"), rules, flag_at(one, "k"), names_at(one, "all"))))
	}
}
'''
(here/'export.wap').write_text(export)
