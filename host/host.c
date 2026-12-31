// What starts wean's programs (wean/Backend), on wasmtime's C library, and what they cannot do themselves: call a function
// of C, and have more than one stack. All else is the runtime's (wean/Runtime/System.lean).
//   host compile [--counted] <program.wasm> <program.cwasm>
//   host run [--on <library.cwasm>] [--linker <command>] [--steps <n> [--pages <n>]] <program.cwasm> <the program's own name> [<argument>…]
// With --steps the program has to end before it took so many instructions of WebAssembly, else it is stopped with the status 124; when it ends
// by itself the host says how many it took. All its stacks take from the same number. It has to be compiled with --counted, which makes it slower. It has few of the words
// that others have (COUNTED_WORDS): it can read files and write its answer. --pages: its memory
// grows to so many pages of 64 KB, then it is told that there is no more. Both are the same on every machine, as seconds and the memory
// that a process takes are not; the version of wasmtime is a part of what is counted.
// A program may be made on a library (wean/Backend/Library.lean): it imports the library's functions and its table from the module
// of the library's stamp, which the library exports too, so none made for another one starts. Who needs no library loads none.
// A program for another library or another wasmtime is made anew by `<command> relink <program>`, and then runs; without a linker, or
// if it fails, the program is refused.
// A program on a library may load plugins while it runs (`load`): modules that are made on that library too, and stay to the end. Such a one
// begins its data and its places in the table at two numbers that it imports, and imports others from the plugins before it.
// A program has as many stacks as its runtime (wean/Runtime/Task.lean) asks for, and one of them runs. `switch(n)` goes on
// with stack n where that left off; the first time, stack n begins with the program's `worker`. Each is an instance of
// the program, and one of its library, on a thread of its own, and all have the one memory, which the modules import.
// An import `c.name` is the function of C of that name. An i32 is a place in the program's memory, given as a pointer (0 as
// NULL), an i64 a number or pointer of C as it is; a result of i32 is an int. `c.name/2` takes any number of arguments after
// the second one. A program whose addresses have 64 bits says which of its i64 are places, by their numbers behind the name:
// `c.name@13`, the first and the third. An import of the module `c:<library>` is a function of that library, where an i32 is a number too, as an f32
// is a `float` and an f64 a `double`: the C that a package brings.
#define _GNU_SOURCE // without it Linux hides asprintf and RTLD_DEFAULT
#include <dirent.h>
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <poll.h>
#include <pthread.h>
#include <signal.h>
#include <spawn.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>
#include <wasm.h>
#include <wasmtime.h>

extern char** environ;

enum { WASM_STACK_BYTES = 64 << 20, HOST_STACK_BYTES = 8 << 20 }; // the host's own calls are on the same stack
enum { PAGE_BITS = 16 };
static const uint64_t MOST_MEMORY = 16ull << 30; // what the largest memory may grow to (`mostPages` in wean/Backend/Wasm.lean)
enum { FAILED = 1, USAGE = 2, AT_LIMIT = 124, TRAPPED = 134 }; // as `timeout` ends, and as a shell gives it for an abort
// Machine code is made for these processors, not for the one that it is made on, so that a program may be carried to another machine.
// A target alone means its first processors, for ARM those of armv8-a; every Mac with an Apple chip has the atomic instructions besides.
#if defined __APPLE__ && defined __aarch64__
static const char *const TARGET = "aarch64-apple-darwin", *const PROCESSOR_PARTS = "has_lse";
#elif defined __APPLE__ && defined __x86_64__
static const char *const TARGET = "x86_64-apple-darwin", *const PROCESSOR_PARTS = "x86-64-v2";
#elif defined __linux__ && defined __aarch64__
static const char *const TARGET = "aarch64-unknown-linux-gnu", *const PROCESSOR_PARTS = NULL;
#elif defined __linux__ && defined __x86_64__
static const char *const TARGET = "x86_64-unknown-linux-gnu", *const PROCESSOR_PARTS = "x86-64-v2";
#else
#error "no target is named for the machine code of this system"
#endif
static const char *const MAIN_ENTRY = "_start", *const WORKER_ENTRY = "worker", *const ON_LIBRARY = "--on", *const LINKER = "--linker",
	*const COUNTED = "--counted", *const STEPS = "--steps", *const PAGES = "--pages";

static void stop(const char* what, const char* why) {
	fprintf(stderr, "Error: %s%s%s\n", what, *why ? ": " : "", why);
	_exit(TRAPPED);
}
static void* room(size_t bytes) {
	void* place = calloc(1, bytes);
	if (!place) stop("the host has no memory left", "");
	return place;
}

// --- the program and its stacks ---

typedef struct {
	int number;
	pthread_cond_t goes_on;
	wasmtime_context_t* context;
	wasmtime_instance_t* instances; // of the first layers
	int instance_count;
} Stack;

static wasm_engine_t* engine;
// a module and what it imports. The library, if there is one, comes before the program, and the plugins behind it
typedef struct {
	wasmtime_module_t* module;
	wasm_importtype_vec_t imports;
	uint64_t data; // where a plugin has its data
} Layer;
static Layer* layers;
static int layer_count;
static wasmtime_linker_t* linker; // what the host itself provides
static wasmtime_sharedmemory_t* memory;
static char** arguments;
static int argument_count;

static pthread_mutex_t turn = PTHREAD_MUTEX_INITIALIZER;
static Stack** stacks;
static int stack_count;
static int running; // the stack whose turn it is; the others wait

// why the last code that did not fit is no code for this host, in wasmtime's words, or the module that it lacked
static char* misfit;
static void set_misfit(const wasm_name_t* text) {
	free(misfit);
	misfit = NULL;
	if (text && asprintf(&misfit, "%.*s", (int)text->size, text->data) < 0) stop("the host has no memory left", "");
}
static bool is_unreadable(wasmtime_error_t* error) {
	if (!error) return false;
	wasm_name_t message;
	wasmtime_error_message(error, &message);
	set_misfit(&message);
	wasm_name_delete(&message);
	wasmtime_error_delete(error);
	return true;
}
static void check(wasmtime_error_t* error, const char* what) {
	if (!error) return;
	wasm_name_t message;
	wasmtime_error_message(error, &message);
	fprintf(stderr, "Error: %s: %.*s\n", what, (int)message.size, message.data);
	_exit(TRAPPED);
}

// how far a program may go, if there is a limit
static struct { uint64_t steps, steps_left, pages; } limit;
// a program that counts how deep its calls go (wean/Backend/Wasm.lean) shows the count, which is negative when it stopped for that
static bool is_too_deep(const Stack* stack);
static _Noreturn void stop_at_limit(void) {
	fprintf(stderr, "Error: stopped after %llu steps\n", (unsigned long long)limit.steps);
	_exit(AT_LIMIT);
}
// One store counts for itself, so the stack that stops hands on what is left, and the one that goes on takes it. Wasmtime looks only where
// a function or a round of a loop begins, so nothing left is too much here as well.
static void hand_on_steps(wasmtime_context_t* context) {
	if (!limit.steps) return;
	check(wasmtime_context_get_fuel(context, &limit.steps_left), "the steps");
	if (!limit.steps_left) stop_at_limit();
}
static void take_steps(wasmtime_context_t* context) {
	if (limit.steps) check(wasmtime_context_set_fuel(context, limit.steps_left), "the steps");
}

static void check_trap(wasm_trap_t* trap) {
	if (!trap) return;
	wasmtime_trap_code_t code;
	if (limit.steps && wasmtime_trap_code(trap, &code) && code == WASMTIME_TRAP_CODE_OUT_OF_FUEL) stop_at_limit();
	if (is_too_deep(stacks[running])) {
		fprintf(stderr, "Error: stopped as its calls go too deep\n");
		_exit(AT_LIMIT);
	}
	wasm_message_t message;
	wasm_trap_message(trap, &message);
	fprintf(stderr, "Error: %.*s\n", (int)message.size, message.data);
	_exit(TRAPPED);
}

// how the host was called
static struct {
	const char *library, *linker, *program;
	char** words;
} call;

// The program's own standard input and output stay untouched.
static bool link_anew(const char* program) {
	if (!call.linker) return false;
	fprintf(stderr, "wean was made again: linking %s anew\n", program);
	posix_spawn_file_actions_t streams;
	posix_spawn_file_actions_init(&streams);
	posix_spawn_file_actions_addopen(&streams, STDIN_FILENO, "/dev/null", O_RDONLY, 0);
	posix_spawn_file_actions_adddup2(&streams, STDERR_FILENO, STDOUT_FILENO);
	pid_t child;
	int status;
	char* order[] = {(char*)call.linker, "relink", (char*)program, NULL};
	if (posix_spawn(&child, call.linker, &streams, NULL, order, environ) != 0) return false;
	while (waitpid(child, &status, 0) < 0) if (errno != EINTR) return false;
	return status == 0;
}
// Then the host begins again as it was called, but without the linker, so that a program which does not fit after that either is refused.
static _Noreturn void make_anew(void) {
	const char* program = realpath(call.program, NULL);
	if (!link_anew(program)) goto refused;
	char** word = call.words;
	while (strcmp(*word, LINKER)) word++;
	do word[0] = word[2]; while (*word++);
	execvp(call.words[0], call.words);
refused:
	if (misfit) fprintf(stderr, "Error: this host cannot run %s: %s\n", program, misfit);
	else fprintf(stderr, "Error: the program was made on another wean than this one: remove %s and make it again\n", program);
	_exit(TRAPPED);
}

static void wait_for_turn(Stack* stack) {
	while (running != stack->number) pthread_cond_wait(&stack->goes_on, &turn);
}

static void* grown(void* row, size_t count, size_t bytes) {
	void* place = realloc(row, count * bytes);
	if (!place) stop("the host has no memory left", "");
	return place;
}
static bool same(const wasm_name_t* name, const char* text) { return name->size == strlen(text) && !memcmp(name->data, text, name->size); }

static bool exported(const Stack* stack, int layer, const wasm_name_t* name, wasmtime_extern_t* item) {
	return wasmtime_instance_export_get(stack->context, &stack->instances[layer], name->data, name->size, item);
}
// the last layer that shows something under this name
static int layer_with(const Stack* stack, const wasm_name_t* name, wasmtime_extern_t* item) {
	int layer = stack->instance_count;
	while (layer-- && !exported(stack, layer, name, item)) {}
	return layer;
}
static bool is_number(const wasm_importtype_t* import) { return wasm_externtype_kind(wasm_importtype_type(import)) == WASM_EXTERN_GLOBAL; }
static const char *const START = "start", *const DATA = "data", *const TABLE = "table", *const DEPTH = "depth";
// an address is of the type that the import has, a place in the table always an i32
static wasmtime_extern_t number_of(const Stack* stack, const wasm_importtype_t* import, uint64_t value) {
	const wasm_globaltype_t* wanted = wasm_externtype_as_globaltype_const(wasm_importtype_type(import));
	bool is_wide = wasm_valtype_kind(wasm_globaltype_content(wanted)) == WASM_I64;
	wasm_globaltype_t* type = wasm_globaltype_new(wasm_valtype_new(is_wide ? WASM_I64 : WASM_I32), WASM_CONST);
	wasmtime_val_t number = {.kind = is_wide ? WASMTIME_I64 : WASMTIME_I32};
	if (is_wide) number.of.i64 = value;
	else number.of.i32 = value;
	wasmtime_extern_t item = {.kind = WASMTIME_EXTERN_GLOBAL};
	check(wasmtime_global_new(stack->context, type, &number, &item.of.global), "a plugin's place");
	wasm_globaltype_delete(type);
	return item;
}
// what a layer imports, for one stack. The import `m.n` is what a layer before it that shows the name m shows as n. What there is none for
// is given back: a number first, for numbers are of other plugins, and all else is of the library
static const wasm_importtype_t* find_imports(const Stack* stack, const Layer* layer, wasmtime_extern_t* items) {
	wasmtime_context_t* context = stack->context;
	const wasm_importtype_t* lacking = NULL;
	for (size_t i = 0; i < layer->imports.size; i++) {
		const wasm_importtype_t* import = layer->imports.data[i];
		const wasm_name_t *from = wasm_importtype_module(import), *name = wasm_importtype_name(import);
		if (wasmtime_linker_get(linker, context, from->data, from->size, name->data, name->size, &items[i])) continue;
		if (same(from, START)) {
			wasmtime_extern_t table;
			if (same(name, DATA)) items[i] = number_of(stack, import, layer->data);
			else if (layer_with(stack, &(wasm_name_t){strlen(TABLE), (char*)TABLE}, &table) >= 0) items[i] = number_of(stack, import, wasmtime_table_size(context, &table.of.table));
			else return import;
			continue;
		}
		int holder = layer_with(stack, from, &items[i]);
		if (holder >= 0 && exported(stack, holder, name, &items[i])) continue;
		if (!lacking || (is_number(import) && !is_number(lacking))) lacking = import;
	}
	return lacking;
}
static wasmtime_extern_t* room_for_imports(const Layer* layer) { return room((layer->imports.size + 1) * sizeof(wasmtime_extern_t)); }
static void instantiate(Stack* stack, const Layer* layer, const wasmtime_extern_t* items) {
	wasm_trap_t* trap = NULL;
	stack->instances = grown(stack->instances, stack->instance_count + 1, sizeof *stack->instances);
	check(wasmtime_instance_new(stack->context, layer->module, items, layer->imports.size, &stack->instances[stack->instance_count], &trap), "the program does not fit this host");
	check_trap(trap);
	stack->instance_count++;
}
// the stack whose turn it is gets an instance of each layer that it has none of
static void take_layers(Stack* stack) {
	while (stack->instance_count < layer_count) {
		const Layer* layer = &layers[stack->instance_count];
		wasmtime_extern_t* items = room_for_imports(layer);
		if (find_imports(stack, layer, items)) set_misfit(NULL), make_anew();
		instantiate(stack, layer, items);
		free(items);
	}
}
static bool is_too_deep(const Stack* stack) {
	wasmtime_extern_t item;
	wasmtime_val_t left;
	if (layer_with(stack, &(wasm_name_t){strlen(DEPTH), (char*)DEPTH}, &item) < 0 || item.kind != WASMTIME_EXTERN_GLOBAL) return false;
	wasmtime_global_get(stack->context, &item.of.global, &left);
	return left.kind == WASMTIME_I32 && left.of.i32 < 0;
}
static void call_entry(const Stack* stack, const char* entry) {
	wasmtime_extern_t function;
	if (layer_with(stack, &(wasm_name_t){strlen(entry), (char*)entry}, &function) < 0) stop("the program lacks an entry", entry);
	wasm_trap_t* trap = NULL;
	wasm_functype_t* type = wasmtime_func_type(stack->context, &function.of.func);
	size_t result_count = wasm_functype_results(type)->size;
	wasm_functype_delete(type);
	wasmtime_val_t* results = room((result_count + 1) * sizeof *results);
	check(wasmtime_func_call(stack->context, &function.of.func, NULL, 0, results, result_count, &trap), "the program failed");
	check_trap(trap);
	free(results);
}

static _Noreturn void leave(int status) {
	if (limit.steps) {
		hand_on_steps(stacks[running]->context);
		fprintf(stderr, "%llu steps\n", (unsigned long long)(limit.steps - limit.steps_left));
	}
	_exit(status);
}

static void* stack_begins(void* given) {
	Stack* stack = given;
	pthread_mutex_lock(&turn);
	wait_for_turn(stack);
	pthread_mutex_unlock(&turn);
	stack->context = wasmtime_store_context(wasmtime_store_new(engine, NULL, NULL));
	take_steps(stack->context);
	take_layers(stack);
	call_entry(stack, stack->number ? WORKER_ENTRY : MAIN_ENTRY);
	if (stack->number) stop("a worker has ended", "");
	leave(EXIT_SUCCESS);
}

// under the lock, or before there is a second thread
static void new_stack(void) {
	stacks = grown(stacks, stack_count + 1, sizeof *stacks);
	Stack* stack = stacks[stack_count] = room(sizeof *stack);
	stack->number = stack_count++;
	pthread_cond_init(&stack->goes_on, NULL);
	pthread_attr_t attributes;
	pthread_t thread;
	pthread_attr_init(&attributes);
	pthread_attr_setstacksize(&attributes, (size_t)WASM_STACK_BYTES + HOST_STACK_BYTES);
	int error = pthread_create(&thread, &attributes, stack_begins, stack);
	if (error) stop("the host has no room for another stack", strerror(error));
}

static int64_t goes_on_with(int64_t next) {
	pthread_mutex_lock(&turn);
	if (next < 0 || next > stack_count) stop("there is no such stack", "");
	Stack* stack = stacks[running];
	hand_on_steps(stack->context);
	if (next == stack_count) new_stack();
	running = next;
	pthread_cond_signal(&stacks[next]->goes_on);
	wait_for_turn(stack);
	pthread_mutex_unlock(&turn);
	take_steps(stack->context);
	take_layers(stack);
	return 0;
}

// --- plugins ---

enum { LOADED, OTHER_WEAN, LACKING, UNREADABLE }; // as wean/Runtime/System.lean counts them
static const char* const BEGIN = "begin";
static int64_t misfit_place(void) { return (intptr_t)misfit; }
static int64_t link_plugin_anew(const char* path) { return link_anew(path); }
static bool provide(const Layer* layer);
static uint8_t* content(const char* path, size_t* size);

// The plugin's code begins there in the file, and its data may lie from `data` on. All that it needs is looked at before anything of it
// runs. Then the stack that runs gets its instance, which brings the data, and the others get theirs when they go on.
static int64_t load_plugin(const char* path, int64_t code_begins, int64_t data) {
	size_t size;
	uint8_t* bytes = content(path, &size);
	Layer layer = {.data = data};
	wasmtime_error_t* error = wasmtime_module_deserialize(engine, bytes + code_begins, size - code_begins, &layer.module);
	free(bytes);
	if (is_unreadable(error)) return UNREADABLE;
	wasmtime_module_imports(layer.module, &layer.imports);
	provide(&layer);
	Stack* stack = stacks[running];
	wasmtime_extern_t* items = room_for_imports(&layer);
	const wasm_importtype_t* lacking = find_imports(stack, &layer, items);
	if (lacking) {
		const wasm_name_t* from = wasm_importtype_module(lacking);
		int refusal = is_number(lacking) ? LACKING : OTHER_WEAN;
		set_misfit(from);
		free(items);
		wasm_importtype_vec_delete(&layer.imports);
		wasmtime_module_delete(layer.module);
		return refusal;
	}
	instantiate(stack, &layer, items);
	free(items);
	call_entry(stack, BEGIN);
	layers = grown(layers, layer_count + 1, sizeof *layers);
	layers[layer_count++] = layer;
	return LOADED;
}

// --- what the program calls ---

static int last_error;
static int64_t error_number(void) { return last_error; }
static int64_t argument_places(void) { return (intptr_t)arguments; }
static int64_t environment_place(void) { return (intptr_t)&environ; }
enum { MAC = 1, LINUX_ARM, LINUX_X86 }; // as wean/Runtime/System.lean counts them; a Mac has the same numbers with either processor
static int64_t system_kind(void) {
#ifdef __APPLE__
	return MAC;
#elif defined __linux__ && defined __aarch64__
	return LINUX_ARM;
#elif defined __linux__ && defined __x86_64__
	return LINUX_X86;
#else
#error "wean/Runtime/System.lean has no numbers of this system"
#endif
}

enum { MOST_ARGUMENTS = 8 }; // of whole numbers and of floats, each
typedef int64_t Row[MOST_ARGUMENTS];
#define ALL(row) row[0], row[1], row[2], row[3], row[4], row[5], row[6], row[7]
// Whole numbers and floats go in registers of their own, so one call serves every mixture of the two. A `float` is the lower
// half of its register. The arguments beyond the eighth are on the stack, where Apple's C has all those a function takes in any number.
typedef int64_t (*Function)(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
	double, double, double, double, double, double, double, double,
	int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t);
typedef double (*FloatFunction)(int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t,
	double, double, double, double, double, double, double, double,
	int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t, int64_t);
typedef double Floats[MOST_ARGUMENTS];
// a result of floats as its bits
static int64_t call_of_c(Function function, const Row whole, const Floats floats, const Row stacked, bool gives_float) {
	if (!gives_float) return function(ALL(whole), ALL(floats), ALL(stacked));
	double result = ((FloatFunction)function)(ALL(whole), ALL(floats), ALL(stacked));
	int64_t bits;
	memcpy(&bits, &result, sizeof bits);
	return bits;
}
// for a function that the program has found itself
static int64_t call_found(Function function, const int64_t* whole, const double* floats, int64_t gives_float) {
	return call_of_c(function, whole, floats, (Row){0}, gives_float);
}
typedef struct { const char* name; Function function; } Named;
static const Named OWN_WORDS[] = {
	{"switch", (Function)goes_on_with}, {"error", (Function)error_number}, {"arguments", (Function)argument_places},
	{"environment", (Function)environment_place}, {"system", (Function)system_kind}, {"call", (Function)call_found},
	{"load", (Function)load_plugin}, {"relink", (Function)link_plugin_anew}, {"lacking", (Function)misfit_place}};
// What C's headers mean by these names, dlsym does not find, but for the last, where the host has something to say first: glibc before 2.33 has `stat` and `lstat` only for its linker, and on
// an Intel Mac the plain names are of functions with an older layout.
static const Named LINKED_WORDS[] = {
	{"stat", (Function)stat}, {"lstat", (Function)lstat}, {"opendir", (Function)opendir}, {"readdir", (Function)readdir},
	{"realpath", (Function)realpath}, {"_exit", (Function)leave}};
// Where steps are counted a program has these words and no others, and they say the same on every machine: it reads files, writes its answer,
// and knows nothing of chance, time, the environment or other programs. The system is always a Mac to it, as another one has other numbers
// and to look them up takes other steps.
static int64_t one_system(void) { return MAC; }
static int always_the_same(void* place, size_t size) { memset(place, 0, size); return 0; }
static const char* unset(const char*) { return NULL; }
enum { MAC_CLOSES_ON_EXEC = 0x1000000 };
static int open_to_read(const char* path, int how) {
	if (how & ~MAC_CLOSES_ON_EXEC) stop("a program whose steps are counted only reads files", path);
	return open(path, O_RDONLY | O_CLOEXEC);
}
// up to there an error has the same number on every system, but for one
enum { LAST_COMMON_ERROR = ERANGE };
static int64_t common_error(void) { return last_error > LAST_COMMON_ERROR || last_error == EAGAIN || last_error == EDEADLK ? EIO : last_error; }
static const Named COUNTED_WORDS[] = {
	{"switch", (Function)goes_on_with}, {"error", (Function)common_error}, {"arguments", (Function)argument_places},
	{"system", (Function)one_system}, {"getentropy", (Function)always_the_same}, {"getenv", (Function)unset},
	{"open", (Function)open_to_read}, {"close", (Function)close}, {"read", (Function)read}, {"write", (Function)write},
	{"lseek", (Function)lseek}, {"poll", (Function)poll}, {"signal", (Function)signal}, {"memcpy", (Function)memcpy},
	{"strlen", (Function)strlen}, {"_exit", (Function)leave}};
#define FIND(table, name) find(table, sizeof table / sizeof *table, name)
static Function find(const Named* table, size_t count, const char* name) {
	for (size_t i = 0; i < count; i++) if (!strcmp(table[i].name, name)) return table[i].function;
	return NULL;
}
static Function function_of_c(const char* name) {
	Function function = FIND(LINKED_WORDS, name);
	return function ? function : (Function)dlsym(RTLD_DEFAULT, name);
}
static const char *const OWN = "wean", *const OF_C = "c", *const OF_LIBRARY = "c:";
static const char ANY_NUMBER_MARK = '/'; // before how many arguments a function has at least, if it takes any number
static const char PLACES_MARK = '@'; // before the numbers of the arguments that are places, a digit each

typedef struct {
	char* name;
	Function function;
	bool of_package;
	int count, fixed;
	enum { PLACE, WIDE_PLACE, NUMBER, SMALL_NUMBER, FLOAT, SMALL_FLOAT } kinds[2 * MOST_ARGUMENTS], result;
} Word;

static void* place(uint64_t address) {
	if (address >= wasmtime_sharedmemory_data_size(memory)) stop("the program gave a place outside its memory", "");
	return address ? wasmtime_sharedmemory_data(memory) + address : NULL;
}

static wasm_trap_t* called(void* given, wasmtime_caller_t* caller, wasmtime_val_raw_t* values, size_t room_for) {
	stacks[running]->context = wasmtime_caller_context(caller);
	Word* word = given;
	// it may be in a library that was loaded later
	if (!word->function && word->of_package) word->function = (Function)dlsym(RTLD_DEFAULT, word->name);
	if (!word->function) stop(limit.steps ? "a program whose steps are counted may not call" : "nobody provides the function", word->name);
	Row whole = {0}, stacked = {0};
	Floats floats = {0};
	int whole_count = 0, float_count = 0;
	for (int i = 0; i < word->count; i++) switch (word->kinds[i]) {
		case PLACE: whole[whole_count++] = (intptr_t)place((uint32_t)values[i].i32); break;
		case WIDE_PLACE: whole[whole_count++] = (intptr_t)place(values[i].i64); break;
		case NUMBER: whole[whole_count++] = values[i].i64; break;
		case SMALL_NUMBER: whole[whole_count++] = (uint32_t)values[i].i32; break;
		case FLOAT: floats[float_count++] = values[i].f64; break;
		case SMALL_FLOAT: memcpy(&floats[float_count++], &values[i].f32, sizeof(float)); break;
	}
	for (int i = word->fixed; i < word->count; i++) stacked[i - word->fixed] = whole[i];
	int64_t result = call_of_c(word->function, whole, floats, stacked, word->result == FLOAT || word->result == SMALL_FLOAT);
	last_error = errno;
	if (!room_for) return NULL;
	if (word->result == NUMBER || word->result == FLOAT) values[0].i64 = result;
	else values[0].i32 = result;
	return NULL;
}

static int kind_of(const wasm_valtype_t* type, bool knows_places) {
	switch (wasm_valtype_kind(type)) {
	case WASM_I32: return knows_places ? PLACE : SMALL_NUMBER;
	case WASM_F32: return SMALL_FLOAT;
	case WASM_F64: return FLOAT;
	default: return NUMBER;
	}
}

static bool is_of_package(const wasm_name_t* from) { return from->size >= strlen(OF_LIBRARY) && !memcmp(from->data, OF_LIBRARY, strlen(OF_LIBRARY)); }
// the library that a package's C is in, or NULL if it is not said which one
static void* library_of(const wasm_name_t* from) {
	size_t mark = strlen(OF_LIBRARY);
	if (from->size == mark) return NULL;
	char* path = strndup(from->data + mark, from->size - mark);
	// lazily: what a function calls has to be there only when that function is called
	void* library = dlopen(path, RTLD_LAZY);
	if (!library) stop("a library of C cannot be loaded", dlerror());
	free(path);
	return library;
}

// NULL for a function of another module
static Word* word_of(const wasm_name_t* from, const wasm_name_t* name, const wasm_functype_t* type) {
	bool of_package = is_of_package(from);
	if (!of_package && !same(from, OWN) && !same(from, OF_C)) return NULL;
	if (of_package && limit.steps) stop("a program whose steps are counted has no library of C", "");
	void* library = of_package ? library_of(from) : NULL;
	const wasm_valtype_vec_t *parameters = wasm_functype_params(type), *results = wasm_functype_results(type);
	Word* word = room(sizeof *word);
	word->name = strndup(name->data, name->size);
	word->of_package = of_package;
	word->count = word->fixed = parameters->size;
	int floats = 0;
	for (int i = 0; i < word->count; i++) {
		int kind = kind_of(parameters->data[i], !of_package);
		if (kind == FLOAT || kind == SMALL_FLOAT) floats++;
		if (floats > MOST_ARGUMENTS || i + 1 - floats > MOST_ARGUMENTS) stop("too many arguments", word->name);
		word->kinds[i] = kind;
	}
	char* places = strchr(word->name, PLACES_MARK);
	if (places) {
		for (char* digit = places + 1; *digit; digit++) {
			int at = *digit - '1';
			if (at < 0 || at >= word->count || word->kinds[at] != NUMBER) stop("a place that is no argument", word->name);
			word->kinds[at] = WIDE_PLACE;
		}
		*places = 0;
	}
	word->result = results->size ? kind_of(results->data[0], false) : NUMBER;
	char* mark = strchr(word->name, ANY_NUMBER_MARK);
	if (mark) *mark = 0, word->fixed = atoi(mark + 1);
	if (limit.steps) word->function = FIND(COUNTED_WORDS, word->name);
	else if (library) word->function = (Function)dlsym(library, word->name);
	else if (of_package) word->function = NULL;
	else if (same(from, OF_C)) word->function = function_of_c(word->name);
	else word->function = FIND(OWN_WORDS, word->name);
	return word;
}

// --- the commands ---

static void make_engine(bool counted) {
	wasm_config_t* config = wasm_config_new();
	wasmtime_config_wasm_threads_set(config, true);
	wasmtime_config_shared_memory_set(config, true);
	wasmtime_config_wasm_tail_call_set(config, true);
	wasmtime_config_wasm_memory64_set(config, true);
	// a memory that instances share cannot move, so it has its place from the beginning; that takes addresses alone
	wasmtime_config_memory_reservation_set(config, MOST_MEMORY);
	// An address of 64 bits is compared with the size of the memory. Wasmtime masks it besides, so that not even a load which the processor
	// only begins to try can read past the end: that guards secrets of a host from programs that it does not trust. This host keeps none from
	// its programs, for they may call any function of C, and the mask costs small programs 6 to 26 % of their time. An address of 32 bits has none.
	wasmtime_config_cranelift_flag_set(config, "enable_heap_access_spectre_mitigation", "false");
	wasmtime_config_max_wasm_stack_set(config, WASM_STACK_BYTES);
	// not used, but it has to be the larger one
	wasmtime_config_async_stack_size_set(config, (size_t)WASM_STACK_BYTES + HOST_STACK_BYTES);
	// the system takes half a minute to clear it away for a program of 100000 functions
	wasmtime_config_native_unwind_info_set(config, false);
	check(wasmtime_config_target_set(config, TARGET), TARGET);
	if (PROCESSOR_PARTS) wasmtime_config_cranelift_flag_enable(config, PROCESSOR_PARTS);
	wasmtime_config_consume_fuel_set(config, counted);
	engine = wasm_engine_new_with_config(config);
	if (!engine) stop("wasmtime refuses the host's configuration", "");
}

// Objects lie all over the memory, so with pages of 4 KB the processor spends much of its time to look up where a page is. The system
// gives large ones where it is asked to; one that has none, or gives them unasked, may refuse, and all goes on as before.
static void ask_for_large_pages(void) {
#ifdef MADV_HUGEPAGE
	madvise(wasmtime_sharedmemory_data(memory), MOST_MEMORY, MADV_HUGEPAGE);
#endif
}

// The memory that a program asks for, but no more than it is allowed.
static wasm_memorytype_t* memory_allowed(const wasm_memorytype_t* wanted) {
	uint64_t pages = wasmtime_memorytype_minimum(wanted), most = 0;
	if (!wasmtime_memorytype_maximum(wanted, &most)) stop("the program's memory has no bound", "");
	if (limit.pages && limit.pages < most) most = limit.pages;
	if (most < pages) stop("the program needs more pages of memory to begin with", "");
	wasm_memorytype_t* allowed;
	check(wasmtime_memorytype_new(pages, true, most, wasmtime_memorytype_is64(wanted), true, PAGE_BITS, &allowed), "the memory");
	return allowed;
}

// Gives the linker the functions and the memory that a module imports; whether it needs a library besides.
static bool provide(const Layer* layer) {
	bool needs_more = false;
	wasmtime_context_t* context = wasmtime_store_context(wasmtime_store_new(engine, NULL, NULL));
	for (size_t i = 0; i < layer->imports.size; i++) {
		const wasm_name_t *from = wasm_importtype_module(layer->imports.data[i]), *name = wasm_importtype_name(layer->imports.data[i]);
		const wasm_externtype_t* type = wasm_importtype_type(layer->imports.data[i]);
		wasmtime_extern_t known;
		if (wasmtime_linker_get(linker, context, from->data, from->size, name->data, name->size, &known)) continue;
		if (wasm_externtype_kind(type) == WASM_EXTERN_MEMORY) {
			wasm_memorytype_t* allowed = memory_allowed(wasm_externtype_as_memorytype_const(type));
			check(wasmtime_sharedmemory_new(engine, allowed, &memory), "the memory");
			wasm_memorytype_delete(allowed);
			ask_for_large_pages();
			wasmtime_extern_t item = {.kind = WASMTIME_EXTERN_SHAREDMEMORY, .of.sharedmemory = memory};
			check(wasmtime_linker_define(linker, context, from->data, from->size, name->data, name->size, &item), "the memory");
			continue;
		}
		Word* word = wasm_externtype_kind(type) == WASM_EXTERN_FUNC ? word_of(from, name, wasm_externtype_as_functype_const(type)) : NULL;
		if (word) check(wasmtime_linker_define_func_unchecked(linker, from->data, from->size, name->data, name->size,
			wasm_externtype_as_functype_const(type), called, word, NULL), word->name);
		else needs_more = true;
	}
	return needs_more;
}

static uint8_t* content(const char* path, size_t* size) {
	FILE* file = fopen(path, "rb");
	struct stat state;
	if (!file || fstat(fileno(file), &state) != 0) stop(path, strerror(errno));
	uint8_t* bytes = room(state.st_size + 1);
	if (fread(bytes, 1, state.st_size, file) != (size_t)state.st_size) stop(path, "not read to its end");
	fclose(file);
	*size = state.st_size;
	return bytes;
}

// a program of one file is a script of two lines, which calls the host with the script itself, then comments, and then the code
static bool is_script(const char* path) {
	char start[2] = "";
	FILE* file = fopen(path, "rb");
	if (!file) stop(path, strerror(errno));
	bool begins = fread(start, 1, 2, file) == 2 && start[0] == '#' && start[1] == '!';
	fclose(file);
	return begins;
}

static wasmtime_error_t* load(const char* program, wasmtime_module_t** module) {
	if (!is_script(program)) return wasmtime_module_deserialize_file(engine, program, module);
	size_t size;
	uint8_t* bytes = content(program, &size);
	uint8_t* code = bytes;
	for (int line = 0; line < 2 || *code == '#'; line++) {
		code = memchr(code, '\n', bytes + size - code);
		if (!code++) stop(program, "a script without a program");
	}
	wasmtime_error_t* error = wasmtime_module_deserialize(engine, code, bytes + size - code, module);
	free(bytes);
	return error;
}

static wasmtime_error_t* take_layer(const char* file, Layer* layer) {
	wasmtime_error_t* error = load(file, &layer->module);
	if (!error) wasmtime_module_imports(layer->module, &layer->imports);
	return error;
}

static void run(void) {
	make_engine(limit.steps);
	linker = wasmtime_linker_new(engine);
	Layer own;
	if (is_unreadable(take_layer(call.program, &own))) make_anew();
	// the memory is as the program asks for it, whose data are behind the library's
	if (provide(&own) && call.library) {
		if (access(call.library, R_OK) != 0) call.linker = NULL, make_anew();
		layers = grown(layers, layer_count + 1, sizeof *layers);
		check(take_layer(call.library, &layers[layer_count]), call.library);
		provide(&layers[layer_count++]);
	}
	layers = grown(layers, layer_count + 1, sizeof *layers);
	layers[layer_count++] = own;
	if (!memory) stop("the program imports no memory", "");
	new_stack();
	for (;;) pause();
}

static void compile(const char* source, const char* target, bool counted) {
	make_engine(counted);
	size_t size;
	uint8_t* bytes = content(source, &size);
	wasmtime_module_t* module;
	check(wasmtime_module_new(engine, bytes, size, &module), source);
	wasm_byte_vec_t code;
	check(wasmtime_module_serialize(module, &code), source);
	// a program that still runs keeps the file it has
	char beside[PATH_MAX];
	snprintf(beside, sizeof beside, "%s.%d", target, (int)getpid());
	FILE* file = fopen(beside, "wb");
	if (!file || fwrite(code.data, 1, code.size, file) != code.size || fclose(file) != 0 || rename(beside, target) != 0) stop(target, strerror(errno));
}

static int wrong_use(void) {
	fputs("usage: host compile [--counted] <program.wasm> <program.cwasm> | host run [--on <library.cwasm>] [--linker <command>] [--steps <n> [--pages <n>]] "
		"<program.cwasm> <name> [<argument>…]\n", stderr);
	return USAGE;
}
// 0 for what is no number above 0
static uint64_t number_in(const char* word) {
	char* end;
	errno = 0;
	unsigned long long value = strtoull(word, &end, 10);
	return *word < '0' || *word > '9' || *end || errno ? 0 : value;
}

int main(int count, char** words) {
	if (count < 4) return wrong_use();
	if (!strcmp(words[1], "compile")) {
		bool counted = !strcmp(words[2], COUNTED);
		if (count != 4 + counted) return wrong_use();
		compile(words[2 + counted], words[3 + counted], counted);
		return EXIT_SUCCESS;
	}
	if (strcmp(words[1], "run")) return wrong_use();
	call.words = words;
	int next = 2;
	for (; next + 3 < count; next += 2)
		if (!strcmp(words[next], ON_LIBRARY)) call.library = words[next + 1];
		else if (!strcmp(words[next], LINKER)) call.linker = words[next + 1];
		else if (!strcmp(words[next], STEPS)) { if (!(limit.steps = limit.steps_left = number_in(words[next + 1]))) return wrong_use(); }
		else if (!strcmp(words[next], PAGES)) { if (!(limit.pages = number_in(words[next + 1]))) return wrong_use(); }
		else break;
	// a limit that depends on the machine is none
	if (limit.pages && !limit.steps) return wrong_use();
	call.program = words[next];
	arguments = words + next + 1, argument_count = count - next - 1;
	run();
}
