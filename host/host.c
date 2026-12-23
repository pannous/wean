// What starts wean's programs (wean/Backend), on wasmtime's C library, and what they cannot do themselves: call a function
// of C, and have more than one stack. All else is the runtime's (wean/Runtime/System.lean).
//   host compile <program.wasm> <program.cwasm>
//   host run [--on <library.cwasm>] [--linker <command>] <program.cwasm> <the program's own name> [<argument>…]
// A program may be made on a library (wean/Backend/Library.lean): it imports the library's functions and its table from the module
// of the library's stamp, which the library exports too, so none made for another one starts. Who needs no library loads none.
// A program for another library or another wasmtime is made anew by `<command> relink <program>`, and then runs; without a linker, or
// if it fails, the program is refused.
// A program has as many stacks as its runtime (wean/Runtime/Task.lean) asks for, and one of them runs. `switch(n)` goes on
// with stack n where that left off; the first time, stack n begins with the program's `worker`. Each is an instance of
// the program, and one of its library, on a thread of its own, and all have the one memory, which the modules import.
// An import `c.name` is the function of C of that name. An i32 is a place in the program's memory, given as a pointer (0 as
// NULL), an i64 a number or pointer of C as it is; a result of i32 is an int. `c.name/2` takes any number of arguments after
// the second one. An import of the module `c:<library>` is a function of that library, where an i32 is a number too, as an f32
// is a `float` and an f64 a `double`: the C that a package brings.
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <pthread.h>
#include <spawn.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>
#include <wasm.h>
#include <wasmtime.h>

extern char** environ;

enum { WASM_STACK_BYTES = 64 << 20, HOST_STACK_BYTES = 8 << 20 }; // the host's own calls are on the same stack
enum { FAILED = 1, USAGE = 2, TRAPPED = 134 }; // the last as a shell gives it for an abort
static const char *const MAIN_ENTRY = "_start", *const WORKER_ENTRY = "worker", *const ON_LIBRARY = "--on", *const LINKER = "--linker";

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
} Stack;

static wasm_engine_t* engine;
// a module and what it imports; the library, if there is one, comes before the program
typedef struct {
	wasmtime_module_t* module;
	wasm_importtype_vec_t imports;
} Layer;
enum { MOST_LAYERS = 2 };
static Layer layers[MOST_LAYERS];
static int layer_count;
static wasmtime_linker_t* linker; // what the host itself provides
static wasmtime_sharedmemory_t* memory;
static char** arguments;
static int argument_count;

static pthread_mutex_t turn = PTHREAD_MUTEX_INITIALIZER;
static Stack** stacks;
static int stack_count;
static int running; // the stack whose turn it is; the others wait

static void check(wasmtime_error_t* error, const char* what) {
	if (!error) return;
	wasm_name_t message;
	wasmtime_error_message(error, &message);
	fprintf(stderr, "Error: %s: %.*s\n", what, (int)message.size, message.data);
	_exit(TRAPPED);
}
static void check_trap(wasm_trap_t* trap) {
	if (!trap) return;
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

// The program's own standard input and output stay untouched. Then the host begins again as it was called, but without the linker, so
// that a program which does not fit after that either is refused.
static _Noreturn void make_anew(void) {
	const char* program = realpath(call.program, NULL);
	if (!call.linker) goto refused;
	fprintf(stderr, "wean was made again: linking %s anew\n", program);
	posix_spawn_file_actions_t streams;
	posix_spawn_file_actions_init(&streams);
	posix_spawn_file_actions_addopen(&streams, STDIN_FILENO, "/dev/null", O_RDONLY, 0);
	posix_spawn_file_actions_adddup2(&streams, STDERR_FILENO, STDOUT_FILENO);
	pid_t child;
	int status;
	char* order[] = {(char*)call.linker, "relink", (char*)program, NULL};
	if (posix_spawn(&child, call.linker, &streams, NULL, order, environ) != 0) goto refused;
	while (waitpid(child, &status, 0) < 0) if (errno != EINTR) goto refused;
	if (status != 0) goto refused;
	char** word = call.words;
	while (strcmp(*word, LINKER)) word++;
	do word[0] = word[2]; while (*word++);
	execvp(call.words[0], call.words);
refused:
	fprintf(stderr, "Error: the program was made on another wean than this one: remove %s and make it again\n", program);
	_exit(TRAPPED);
}

static void wait_for_turn(Stack* stack) {
	while (running != stack->number) pthread_cond_wait(&stack->goes_on, &turn);
}

typedef wasmtime_instance_t Instances[MOST_LAYERS];

static bool exported(wasmtime_context_t* context, const Instances instances, int layer, const wasm_name_t* name, wasmtime_extern_t* item) {
	return wasmtime_instance_export_get(context, &instances[layer], name->data, name->size, item);
}
static void instantiate(wasmtime_context_t* context, Instances instances, int layer) {
	const wasm_importtype_vec_t* imports = &layers[layer].imports;
	wasmtime_extern_t* items = room((imports->size + 1) * sizeof *items);
	for (size_t i = 0; i < imports->size; i++) {
		const wasm_name_t *from = wasm_importtype_module(imports->data[i]), *name = wasm_importtype_name(imports->data[i]);
		if (wasmtime_linker_get(linker, context, from->data, from->size, name->data, name->size, &items[i])) continue;
		if (!layer) stop("the program needs a library", "");
		if (!exported(context, instances, layer - 1, from, &items[i])) make_anew();
		if (!exported(context, instances, layer - 1, name, &items[i])) stop("the library lacks a function", "");
	}
	wasm_trap_t* trap = NULL;
	check(wasmtime_instance_new(context, layers[layer].module, items, imports->size, &instances[layer], &trap), "the program does not fit this host");
	check_trap(trap);
	free(items);
}

static void* stack_begins(void* given) {
	Stack* stack = given;
	pthread_mutex_lock(&turn);
	wait_for_turn(stack);
	pthread_mutex_unlock(&turn);
	const char* entry = stack->number ? WORKER_ENTRY : MAIN_ENTRY;
	wasmtime_context_t* context = wasmtime_store_context(wasmtime_store_new(engine, NULL, NULL));
	Instances instances;
	for (int layer = 0; layer < layer_count; layer++) instantiate(context, instances, layer);
	wasmtime_extern_t function;
	int layer = layer_count;
	do if (!layer--) stop("the program lacks an entry", entry);
	while (!wasmtime_instance_export_get(context, &instances[layer], entry, strlen(entry), &function));
	wasm_trap_t* trap = NULL;
	size_t result_count = wasm_functype_results(wasmtime_func_type(context, &function.of.func))->size;
	wasmtime_val_t* results = room((result_count + 1) * sizeof *results);
	check(wasmtime_func_call(context, &function.of.func, NULL, 0, results, result_count, &trap), "the program failed");
	check_trap(trap);
	if (stack->number) stop("a worker has ended", "");
	_exit(EXIT_SUCCESS);
}

// under the lock, or before there is a second thread
static void new_stack(void) {
	stacks = realloc(stacks, (stack_count + 1) * sizeof *stacks);
	Stack* stack = stacks ? stacks[stack_count] = room(sizeof *stack) : NULL;
	if (!stack) stop("the host has no memory left", "");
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
	if (next == stack_count) new_stack();
	running = next;
	pthread_cond_signal(&stacks[next]->goes_on);
	wait_for_turn(stack);
	pthread_mutex_unlock(&turn);
	return 0;
}

// --- what the program calls ---

static int last_error;
static int64_t error_number(void) { return last_error; }
static int64_t argument_places(void) { return (intptr_t)arguments; }
static int64_t environment_place(void) { return (intptr_t)&environ; }
enum { MAC_ARM = 1, LINUX_ARM, LINUX_X86 }; // as wean/Runtime/System.lean counts them
static int64_t system_kind(void) {
#if defined __APPLE__ && defined __aarch64__
	return MAC_ARM;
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
static const struct { const char* name; Function function; } OWN_WORDS[] = {
	{"switch", (Function)goes_on_with}, {"error", (Function)error_number}, {"arguments", (Function)argument_places},
	{"environment", (Function)environment_place}, {"system", (Function)system_kind}, {"call", (Function)call_found}};
static const char *const OWN = "wean", *const OF_C = "c", *const OF_LIBRARY = "c:";
static const char ANY_NUMBER_MARK = '/'; // before how many arguments a function has at least, if it takes any number

typedef struct {
	char* name;
	Function function;
	int count, fixed;
	enum { PLACE, NUMBER, SMALL_NUMBER, FLOAT, SMALL_FLOAT } kinds[2 * MOST_ARGUMENTS], result;
} Word;

static void* place(uint32_t address) {
	if (address >= wasmtime_sharedmemory_data_size(memory)) stop("the program gave a place outside its memory", "");
	return address ? wasmtime_sharedmemory_data(memory) + address : NULL;
}

static wasm_trap_t* called(void* given, wasmtime_caller_t* caller, wasmtime_val_raw_t* values, size_t room_for) {
	(void)caller;
	const Word* word = given;
	if (!word->function) stop("nobody provides the function", word->name);
	Row whole = {0}, stacked = {0};
	Floats floats = {0};
	int whole_count = 0, float_count = 0;
	for (int i = 0; i < word->count; i++) switch (word->kinds[i]) {
		case PLACE: whole[whole_count++] = (intptr_t)place(values[i].i32); break;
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

static bool same(const wasm_name_t* name, const char* text) { return name->size == strlen(text) && !memcmp(name->data, text, name->size); }

static int kind_of(const wasm_valtype_t* type, bool knows_places) {
	switch (wasm_valtype_kind(type)) {
	case WASM_I32: return knows_places ? PLACE : SMALL_NUMBER;
	case WASM_F32: return SMALL_FLOAT;
	case WASM_F64: return FLOAT;
	default: return NUMBER;
	}
}

// the library that a package's C is in, or NULL
static void* library_of(const wasm_name_t* from) {
	size_t mark = strlen(OF_LIBRARY);
	if (from->size <= mark || memcmp(from->data, OF_LIBRARY, mark)) return NULL;
	char* path = strndup(from->data + mark, from->size - mark);
	// lazily: what a function calls has to be there only when that function is called
	void* library = dlopen(path, RTLD_LAZY);
	if (!library) stop("a library of C cannot be loaded", dlerror());
	free(path);
	return library;
}

// NULL for a function of another module
static Word* word_of(const wasm_name_t* from, const wasm_name_t* name, const wasm_functype_t* type) {
	void* library = library_of(from);
	if (!library && !same(from, OWN) && !same(from, OF_C)) return NULL;
	const wasm_valtype_vec_t *parameters = wasm_functype_params(type), *results = wasm_functype_results(type);
	Word* word = room(sizeof *word);
	word->name = strndup(name->data, name->size);
	word->count = word->fixed = parameters->size;
	int floats = 0;
	for (int i = 0; i < word->count; i++) {
		int kind = kind_of(parameters->data[i], !library);
		if (kind == FLOAT || kind == SMALL_FLOAT) floats++;
		if (floats > MOST_ARGUMENTS || i + 1 - floats > MOST_ARGUMENTS) stop("too many arguments", word->name);
		word->kinds[i] = kind;
	}
	word->result = results->size ? kind_of(results->data[0], false) : NUMBER;
	char* mark = strchr(word->name, ANY_NUMBER_MARK);
	if (mark) *mark = 0, word->fixed = atoi(mark + 1);
	if (library) word->function = (Function)dlsym(library, word->name);
	else if (same(from, OF_C)) word->function = (Function)dlsym(RTLD_DEFAULT, word->name);
	else for (size_t i = 0; i < sizeof OWN_WORDS / sizeof *OWN_WORDS; i++)
		if (!strcmp(OWN_WORDS[i].name, word->name)) word->function = OWN_WORDS[i].function;
	return word;
}

// --- the commands ---

static void make_engine(void) {
	wasm_config_t* config = wasm_config_new();
	wasmtime_config_wasm_threads_set(config, true);
	wasmtime_config_shared_memory_set(config, true);
	wasmtime_config_wasm_tail_call_set(config, true);
	wasmtime_config_max_wasm_stack_set(config, WASM_STACK_BYTES);
	// not used, but it has to be the larger one
	wasmtime_config_async_stack_size_set(config, (size_t)WASM_STACK_BYTES + HOST_STACK_BYTES);
	// the system takes half a minute to clear it away for a program of 100000 functions
	wasmtime_config_native_unwind_info_set(config, false);
	engine = wasm_engine_new_with_config(config);
	if (!engine) stop("wasmtime refuses the host's configuration", "");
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
			check(wasmtime_sharedmemory_new(engine, wasm_externtype_as_memorytype_const(type), &memory), "the memory");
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
	make_engine();
	linker = wasmtime_linker_new(engine);
	Layer own;
	if (take_layer(call.program, &own)) make_anew();
	// the memory is as the program asks for it, whose data are behind the library's
	if (provide(&own) && call.library) {
		if (access(call.library, R_OK) != 0) call.linker = NULL, make_anew();
		check(take_layer(call.library, &layers[layer_count++]), call.library);
		provide(&layers[0]);
	}
	layers[layer_count++] = own;
	if (!memory) stop("the program imports no memory", "");
	new_stack();
	for (;;) pause();
}

static void compile(const char* source, const char* target) {
	make_engine();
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

int main(int count, char** words) {
	if (count == 4 && !strcmp(words[1], "compile")) compile(words[2], words[3]);
	else if (count >= 4 && !strcmp(words[1], "run")) {
		call.words = words;
		int next = 2;
		for (; next + 3 < count; next += 2)
			if (!strcmp(words[next], ON_LIBRARY)) call.library = words[next + 1];
			else if (!strcmp(words[next], LINKER)) call.linker = words[next + 1];
			else break;
		call.program = words[next];
		arguments = words + next + 1, argument_count = count - next - 1;
		run();
	} else {
		fputs("usage: host compile <program.wasm> <program.cwasm> | host run [--on <library.cwasm>] [--linker <command>] <program.cwasm> <name> [<argument>…]\n", stderr);
		return USAGE;
	}
	return EXIT_SUCCESS;
}
