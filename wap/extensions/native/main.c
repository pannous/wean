// The C entry of a native wap program (wap/extensions/native/build.sh): wasm2c's module of the program, named program,
// run by lib/native/wasi.c, which answers its WASI calls over libc and holds main(); the glue build.sh writes with
// glue.awk calls the C functions the program imports. wasm2c takes no GC type, so the program keeps its texts, lists,
// enums and class instances in the memory (wap/extensions/native/memory.wap); maps, `any`, enums whose cases have
// fields and try/catch stay GC values a native program cannot use
#include <limits.h>
#include <string.h>
#include "program.h"
#include "native/wasi.c"

// the module's memory, where an address the program gives C points
#define wasi_memory(library) (((struct w2c_wasi__snapshot__preview1*)(library))->memory->data)
#include "native/libraries.h"
// the C function of that name in the process (libc, the executable's, a library it links); a missing one stops here
static void* c_function(const char* name) { return native_function("c", name); }
#include "glue.c"
#include "native/native_call.h"
#include "native/callbacks.h"
#include "native/fields.h"

// the host words of a module the program runs through wasmtime (the native wap's host_words.wap): wasmtime calls this
// with an import's record, and the program's exported host_word answers it (glue.awk defines PROGRAM_HOST_WORD for a program exporting one)
#ifdef PROGRAM_HOST_WORD
// the caller of the host word in progress, whose store the words about a program's own run answer (lib/collector.wap)
static void* calling = NULL;
void* wap_host_callback(void* word, void* caller, const void* given, size_t count, void* results, size_t results_count) {
	void* outer = calling;
	calling = caller;
	w2c_program_host_word(running_wasi->program, (u64)word, (u64)caller, (u64)given, count, (u64)results, results_count);
	calling = outer;
	return NULL;
}
static void* calling_store(void) { return ((void* (*)(void*))c_function("wasmtime_caller_context"))(calling); }
// a collection of the calling program's heap now, and whether a full heap collects or stops its run
// (warp_context_collecting_set); wasmtime collects only out of a full heap, so a run of paused collecting stops there
void wap_collect(void) {
	if (((void* (*)(void*))c_function("wasmtime_context_gc"))(calling_store())) { fprintf(stderr, "wap: the heap could not be collected\n"); exit(1); }
}
void wap_collecting(int64_t collecting) { ((void (*)(void*, bool))c_function("warp_context_collecting_set"))(calling_store(), collecting); }
#endif

// WASI's path_readlink for a module the native wap runs (run.wap imports_linked), as POSIX's: wasmtime's refuses a link
// to an absolute path, which a path through a linked folder needs (types/host.wap real_path). The path is the root
// folder's from "/", or the current folder's, the process's own; every place it is given must lie in the module's
// memory. A wasmtime value's number is past its kind
enum { CURRENT_FOLDER = 3, ROOT_FOLDER = 4, READLINK_VALUES = 6, WASMTIME_VALUE_BYTES = 32, WASMTIME_NUMBER_AT = 8, WASMTIME_EXTERN_BYTES = 32 };
enum { CLOCK_TIME_AT = 2 };
enum { WASI_BAD_FOLDER = 8, WASI_FAULT = 21, WASI_NAME_TOO_LONG = 37 };
static bool within(uint64_t at, uint64_t length, uint64_t size) { return at + length <= size; }
// the error of the call of these values on a memory of this size, 0 when the link's target and length are written
static uint32_t readlink_answered(uint8_t* memory, size_t size, const uint32_t* value) {
	uint32_t folder = value[0], path_at = value[1], length = value[2], target_at = value[3], room = value[4], used_at = value[5];
	if (folder != CURRENT_FOLDER && folder != ROOT_FOLDER) return WASI_BAD_FOLDER;
	if (!within(path_at, length, size) || !within(target_at, room, size) || !within(used_at, 4, size)) return WASI_FAULT;
	if (length > PATH_MAX) return WASI_NAME_TOO_LONG;
	char path[PATH_MAX + 2] = "/";
	memcpy(path + 1, memory + path_at, length);
	path[length + 1] = 0;
	ssize_t used = readlink(folder == ROOT_FOLDER ? path : path + 1, (char*)memory + target_at, room);
	if (used < 0) return WASI_INVALID;
	memcpy(memory + used_at, &(uint32_t){(uint32_t)used}, 4);
	return 0;
}
// a wasmtime value's 32-bit number, the i-th of those given
static uint32_t given_number(const uint8_t* given, int i) {
	uint32_t number;
	memcpy(&number, given + i * WASMTIME_VALUE_BYTES + WASMTIME_NUMBER_AT, 4);
	return number;
}
// the caller's memory, its size set
static uint8_t* caller_memory(void* caller, size_t* size) {
	uint8_t memory_extern[WASMTIME_EXTERN_BYTES];
	((bool (*)(void*, const char*, size_t, void*))c_function("wasmtime_caller_export_get"))(caller, "memory", strlen("memory"), memory_extern);
	void* context = ((void* (*)(void*))c_function("wasmtime_caller_context"))(caller);
	void* memory = memory_extern + WASMTIME_NUMBER_AT;
	*size = ((size_t (*)(void*, void*))c_function("wasmtime_memory_data_size"))(context, memory);
	return ((uint8_t* (*)(void*, void*))c_function("wasmtime_memory_data"))(context, memory);
}
// a WASI call's error, 0 for none, as its one result
static void* answered(uint8_t* results, uint32_t answer) {
	memset(results, 0, WASMTIME_VALUE_BYTES);
	memcpy(results + WASMTIME_NUMBER_AT, &answer, 4);
	return NULL;
}
void* wap_path_readlink(void* data, void* caller, const uint8_t* given, size_t count, uint8_t* results, size_t results_count) {
	(void)data, (void)count, (void)results_count;
	uint32_t value[READLINK_VALUES];
	for (int i = 0; i < READLINK_VALUES; i++) value[i] = given_number(given, i);
	size_t size;
	uint8_t* bytes = caller_memory(caller, &size);
	return answered(results, readlink_answered(bytes, size, value));
}

// WASI's clock_time_get for a module the native wap runs (run.wap imports_linked), as a native program's (wasi.c
// clock_answered): wasmtime's refuses the CPU clocks and has no instructions clock
void* wap_clock_time_get(void* data, void* caller, const uint8_t* given, size_t count, uint8_t* results, size_t results_count) {
	(void)data, (void)count, (void)results_count;
	size_t size;
	uint8_t* bytes = caller_memory(caller, &size);
	uint32_t time_at = given_number(given, CLOCK_TIME_AT);
	uint64_t time = 0;
	uint32_t answer = within(time_at, sizeof time, size) ? clock_answered(given_number(given, 0), &time) : WASI_FAULT;
	if (!answer) memcpy(bytes + time_at, &time, sizeof time);
	return answered(results, answer);
}

// the native wap's clock (run.wap engine_made): a thread ticking the engine's epoch once a second, so a store's epoch
// deadline counts seconds; a thread wap cannot start, as the program's code runs on one only. wasmtime is found by name,
// so a program that links no wasmtime builds as before
#include <pthread.h>
#include <unistd.h>
static void* epoch_ticking(void* engine) {
	void (*epoch_incremented)(void*) = (void (*)(void*))native_function("c", "wasmtime_engine_increment_epoch");
	for (;;) { sleep(1); epoch_incremented(engine); }
	return NULL;
}
// the library folder the native wap found beside its compiler (linking.wap), which the programs it runs read
// (lib/host/native/platform.wap library_folder); NULL till it is told
static const char* library_folder = NULL;
void wap_library_folder_set(const char* folder) { library_folder = strdup(folder); }
const char* wap_library_folder(void) { return library_folder; }
// the options of the run the native wap tells the programs it runs, a `name=value` line each (driver.wap options_taken),
// which they read (lib/os.wap run_option); NULL till it is told
static const char* run_options = NULL;
void wap_run_options_set(const char* options) { run_options = strdup(options); }
const char* wap_run_options(void) { return run_options; }
// an address of the program's memory as a host pointer: the glue hands an address argument over translated (glue.awk
// c_value), so the translated address is the answer (c.wap host_of)
void* wap_host_pointer(void* translated) { return translated; }
// wap's seed folder built into this executable, a tar archive (build.sh --standalone: WAP_SEED its path, WAP_SEED_NAME
// its name), which linking.wap unpacks once into the cache folder; a build without one names none, its seed folder
// beside it
#ifdef WAP_SEED
static const unsigned char seed_archive[] = {
#embed WAP_SEED
};
const char* wap_seed_name(void) { return WAP_SEED_NAME; }
const unsigned char* wap_seed(void) { return seed_archive; }
int64_t wap_seed_size(void) { return sizeof seed_archive; }
#else
const char* wap_seed_name(void) { return ""; }
#endif
// when this executable was built (commands.wap version)
const char* wap_built(void) { return __DATE__ " " __TIME__; }
void epoch_ticker_started(int64_t engine) {
	pthread_t ticker;
	pthread_create(&ticker, NULL, epoch_ticking, (void*)(intptr_t)engine);
	pthread_detach(ticker);
}

void run_main(w2c_program* program) { w2c_program_main(program); }
