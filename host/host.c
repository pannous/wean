// The host of wean's programs (wean/Backend), on wasmtime's C library: WASI for what the runtime asks of the system, and
// one function more, `wean.switch`.
//   host compile <program.wasm> <program.cwasm>
//   host run <program.cwasm> <the program's own name> [<argument>…]
// A program has as many stacks as its runtime (wean/Runtime/Task.lean) asks for, and one of them runs. `switch(n)` goes on
// with stack n where that left off; the first time, stack n begins with the program's `worker`. Each is an instance of
// the module on a thread of its own, and all have the one memory, which the module imports.
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <pthread.h>
#include <signal.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/random.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>
#include <wasm.h>
#include <wasmtime.h>

extern char** environ;

enum { WASM_STACK_BYTES = 64 << 20, HOST_STACK_BYTES = 8 << 20 }; // the host's own calls are on the same stack
enum { FAILED = 1, USAGE = 2, TRAPPED = 134 }; // the last as a shell gives it for an abort
static const char *const MAIN_ENTRY = "_start", *const WORKER_ENTRY = "worker";
static const char *const FOLDERS[] = {".", "/"}; // what the program finds opened, from FIRST_FOLDER on
enum { FIRST_FOLDER = 3, FOLDER_COUNT = sizeof FOLDERS / sizeof *FOLDERS };
enum { NANOSECONDS = 1000000000 };
enum { MOST_RANDOM_BYTES = 256 }; // getentropy gives no more at once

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
static wasmtime_module_t* module;
static wasmtime_linker_t* linker;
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

static void wait_for_turn(Stack* stack) {
	while (running != stack->number) pthread_cond_wait(&stack->goes_on, &turn);
}

static void* stack_begins(void* given) {
	Stack* stack = given;
	pthread_mutex_lock(&turn);
	wait_for_turn(stack);
	pthread_mutex_unlock(&turn);
	const char* entry = stack->number ? WORKER_ENTRY : MAIN_ENTRY;
	wasmtime_context_t* context = wasmtime_store_context(wasmtime_store_new(engine, NULL, NULL));
	wasmtime_instance_t instance;
	wasm_trap_t* trap = NULL;
	check(wasmtime_linker_instantiate(linker, context, module, &instance, &trap), "the program does not fit this host");
	check_trap(trap);
	wasmtime_extern_t function;
	if (!wasmtime_instance_export_get(context, &instance, entry, strlen(entry), &function)) stop("the program lacks an entry", entry);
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

typedef const wasmtime_val_raw_t* Given;

static uint32_t goes_on_with(Given given) {
	int next = given[0].i32;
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

// --- WASI ---

// the system's errors by WASI's numbers, which begin at 1
static const int ERRORS[] = {
	E2BIG, EACCES, EADDRINUSE, EADDRNOTAVAIL, EAFNOSUPPORT, EAGAIN, EALREADY, EBADF, EBADMSG, EBUSY, ECANCELED, ECHILD,
	ECONNABORTED, ECONNREFUSED, ECONNRESET, EDEADLK, EDESTADDRREQ, EDOM, EDQUOT, EEXIST, EFAULT, EFBIG, EHOSTUNREACH, EIDRM,
	EILSEQ, EINPROGRESS, EINTR, EINVAL, EIO, EISCONN, EISDIR, ELOOP, EMFILE, EMLINK, EMSGSIZE, EMULTIHOP, ENAMETOOLONG,
	ENETDOWN, ENETRESET, ENETUNREACH, ENFILE, ENOBUFS, ENODEV, ENOENT, ENOEXEC, ENOLCK, ENOLINK, ENOMEM, ENOMSG, ENOPROTOOPT,
	ENOSPC, ENOSYS, ENOTCONN, ENOTDIR, ENOTEMPTY, ENOTRECOVERABLE, ENOTSOCK, ENOTSUP, ENOTTY, ENXIO, EOVERFLOW, EOWNERDEAD,
	EPERM, EPIPE, EPROTO, EPROTONOSUPPORT, EPROTOTYPE, ERANGE, EROFS, ESPIPE, ESRCH, ESTALE, ETIMEDOUT, ETXTBSY, EXDEV};
enum { ERROR_COUNT = sizeof ERRORS / sizeof *ERRORS };

static uint32_t error_of(int number) {
	for (int i = 0; i < ERROR_COUNT; i++) if (ERRORS[i] == number) return i + 1;
	return error_of(EIO);
}
// the answer of a call that gives -1 when it fails
static uint32_t answer(long long result) { return result < 0 ? error_of(errno) : 0; }

// The program's bytes from an address on.
static uint8_t* at(uint32_t address, uint64_t length) {
	if (address + length > wasmtime_sharedmemory_data_size(memory)) stop("the program gave the host a place outside its memory", "");
	return wasmtime_sharedmemory_data(memory) + address;
}
static uint32_t load32(uint32_t address) { uint32_t value; memcpy(&value, at(address, sizeof value), sizeof value); return value; }
static void store32(uint32_t address, uint32_t value) { memcpy(at(address, sizeof value), &value, sizeof value); }
static void store64(uint32_t address, uint64_t value) { memcpy(at(address, sizeof value), &value, sizeof value); }

typedef struct { char text[PATH_MAX]; } Path;
// a path that is too long is refused by the system
static Path path_at(uint32_t address, uint32_t length) {
	Path path = {{0}};
	size_t kept = length < sizeof path.text ? length : sizeof path.text - 1;
	memcpy(path.text, at(address, length), kept);
	return path;
}
#define PATH(address, length) path_at(given[address].i32, given[length].i32).text

static uint32_t moved(Given given, bool writing) {
	uint32_t total = 0;
	for (uint32_t i = 0; i < (uint32_t)given[2].i32; i++) {
		uint32_t row = given[1].i32 + 8 * i, length = load32(row + 4);
		uint8_t* bytes = at(load32(row), length);
		ssize_t done;
		do done = writing ? write(given[0].i32, bytes, length) : read(given[0].i32, bytes, length);
		while (done < 0 && errno == EINTR);
		if (done < 0) return answer(done);
		total += done;
		if (done < length) break;
	}
	store32(given[3].i32, total);
	return 0;
}
static uint32_t fd_write(Given given) { return moved(given, true); }
static uint32_t fd_read(Given given) { return moved(given, false); }
static uint32_t fd_close(Given given) { return answer(close(given[0].i32)); }
static uint32_t fd_seek(Given given) {
	static const int ORIGINS[] = {SEEK_SET, SEEK_CUR, SEEK_END};
	uint32_t origin = given[2].i32;
	if (origin >= sizeof ORIGINS / sizeof *ORIGINS) return error_of(EINVAL);
	off_t reached = lseek(given[0].i32, given[1].i64, ORIGINS[origin]);
	if (reached >= 0) store64(given[3].i32, reached);
	return answer(reached);
}
static uint32_t fd_filestat_set_size(Given given) { return answer(ftruncate(given[0].i32, given[1].i64)); }

enum { BLOCK_DEVICE = 1, CHARACTER_DEVICE = 2, FOLDER = 3, FILE_ = 4, SOCKET = 6, LINK = 7 };
static uint8_t kind_of(mode_t mode) {
	return S_ISDIR(mode) ? FOLDER : S_ISREG(mode) ? FILE_ : S_ISLNK(mode) ? LINK : S_ISCHR(mode) ? CHARACTER_DEVICE :
		S_ISBLK(mode) ? BLOCK_DEVICE : S_ISSOCK(mode) ? SOCKET : 0;
}
enum { FILE_STATE_BYTES = 24 };
static uint32_t fd_fdstat_get(Given given) {
	struct stat state;
	int result = fstat(given[0].i32, &state);
	if (result == 0) *(uint8_t*)memset(at(given[1].i32, FILE_STATE_BYTES), 0, FILE_STATE_BYTES) = kind_of(state.st_mode);
	return answer(result);
}
#ifdef __APPLE__
#define TIME_OF(state, which) (state).st_##which##timespec
#else
#define TIME_OF(state, which) (state).st_##which##tim
#endif
static uint64_t nanoseconds(struct timespec time) { return (uint64_t)time.tv_sec * NANOSECONDS + time.tv_nsec; }

enum { FOLLOWS = 1 };
static uint32_t path_filestat_get(Given given) {
	struct stat state;
	int result = fstatat(given[0].i32, PATH(2, 3), &state, given[1].i32 & FOLLOWS ? 0 : AT_SYMLINK_NOFOLLOW);
	if (result == 0) {
		uint64_t row[] = {state.st_dev, state.st_ino, kind_of(state.st_mode), state.st_nlink, state.st_size,
			nanoseconds(TIME_OF(state, a)), nanoseconds(TIME_OF(state, m)), nanoseconds(TIME_OF(state, c))};
		memcpy(at(given[4].i32, sizeof row), row, sizeof row);
	}
	return answer(result);
}
enum { CREATES = 1, OPENS_FOLDER = 2, EXCLUSIVE = 4, EMPTIES = 8 };
enum { MAY_READ = 1 << 1, MAY_WRITE = 1 << 6 };
enum { APPENDS = 1 };
static uint32_t path_open(Given given) {
	int how = given[4].i32, rights = given[5].i64;
	int file = openat(given[0].i32, PATH(2, 3),
		(rights & MAY_WRITE ? rights & MAY_READ ? O_RDWR : O_WRONLY : O_RDONLY) | O_CLOEXEC |
		(given[1].i32 & FOLLOWS ? 0 : O_NOFOLLOW) | (how & CREATES ? O_CREAT : 0) | (how & OPENS_FOLDER ? O_DIRECTORY : 0) |
		(how & EXCLUSIVE ? O_EXCL : 0) | (how & EMPTIES ? O_TRUNC : 0) | (given[7].i32 & APPENDS ? O_APPEND : 0), 0666);
	if (file >= 0) store32(given[8].i32, file);
	return answer(file);
}
static uint32_t path_create_directory(Given given) { return answer(mkdirat(given[0].i32, PATH(1, 2), 0777)); }
static uint32_t path_remove_directory(Given given) { return answer(unlinkat(given[0].i32, PATH(1, 2), AT_REMOVEDIR)); }
static uint32_t path_unlink_file(Given given) { return answer(unlinkat(given[0].i32, PATH(1, 2), 0)); }
static uint32_t path_rename(Given given) { return answer(renameat(given[0].i32, PATH(1, 2), given[3].i32, PATH(4, 5))); }
static uint32_t path_link(Given given) {
	return answer(linkat(given[0].i32, PATH(2, 3), given[4].i32, PATH(5, 6), given[1].i32 & FOLLOWS ? AT_SYMLINK_FOLLOW : 0));
}
static uint32_t path_readlink(Given given) {
	ssize_t used = readlinkat(given[0].i32, PATH(1, 2), (char*)at(given[3].i32, given[4].i32), given[4].i32);
	if (used >= 0) store32(given[5].i32, used);
	return answer(used);
}

typedef struct { uint64_t next, number; uint32_t name_length; uint8_t kind, unused[3]; } Entry;
// The entries from the start-th on, the last one cut where the room ends; its mark is the number of the next.
static uint32_t fd_readdir(Given given) {
	uint32_t size = given[2].i32, used = 0;
	uint8_t* place = at(given[1].i32, size);
	DIR* folder = fdopendir(openat(given[0].i32, ".", O_RDONLY | O_DIRECTORY | O_CLOEXEC));
	if (!folder) return answer(-1);
	struct dirent* found;
	for (uint64_t i = 1; used < size && (found = readdir(folder)); i++) {
		if (i <= (uint64_t)given[3].i64) continue;
		Entry entry = {.next = i, .number = found->d_ino, .name_length = strlen(found->d_name), .kind = kind_of(DTTOIF(found->d_type))};
		const struct { const void* bytes; uint32_t length; } parts[] = {{&entry, sizeof entry}, {found->d_name, entry.name_length}};
		for (int part = 0; part < 2; part++) {
			uint32_t length = parts[part].length < size - used ? parts[part].length : size - used;
			memcpy(place + used, parts[part].bytes, length);
			used += length;
		}
	}
	closedir(folder);
	store32(given[4].i32, used);
	return 0;
}

static const char* folder_name(int file) { return file >= FIRST_FOLDER && file < FIRST_FOLDER + FOLDER_COUNT ? FOLDERS[file - FIRST_FOLDER] : NULL; }
static uint32_t fd_prestat_get(Given given) {
	const char* name = folder_name(given[0].i32);
	if (!name) return error_of(EBADF);
	store32(given[1].i32, 0); // the only kind there is: a folder
	store32(given[1].i32 + 4, strlen(name));
	return 0;
}
static uint32_t fd_prestat_dir_name(Given given) {
	const char* name = folder_name(given[0].i32);
	if (!name) return error_of(EBADF);
	memcpy(at(given[1].i32, given[2].i32), name, strnlen(name, (uint32_t)given[2].i32));
	return 0;
}

static uint32_t texts_sizes(char** texts, int count, Given given) {
	uint32_t bytes = 0;
	for (int i = 0; i < count; i++) bytes += strlen(texts[i]) + 1;
	store32(given[0].i32, count);
	store32(given[1].i32, bytes);
	return 0;
}
static uint32_t texts_get(char** texts, int count, Given given) {
	uint32_t place = given[1].i32;
	for (int i = 0; i < count; i++) {
		uint32_t length = strlen(texts[i]) + 1;
		store32(given[0].i32 + 4 * i, place);
		memcpy(at(place, length), texts[i], length);
		place += length;
	}
	return 0;
}
static int variable_count(void) { int count = 0; while (environ[count]) count++; return count; }
static uint32_t args_sizes_get(Given given) { return texts_sizes(arguments, argument_count, given); }
static uint32_t args_get(Given given) { return texts_get(arguments, argument_count, given); }
static uint32_t environ_sizes_get(Given given) { return texts_sizes(environ, variable_count(), given); }
static uint32_t environ_get(Given given) { return texts_get(environ, variable_count(), given); }

static uint32_t clock_time_get(Given given) {
	static const clockid_t CLOCKS[] = {CLOCK_REALTIME, CLOCK_MONOTONIC, CLOCK_PROCESS_CPUTIME_ID, CLOCK_THREAD_CPUTIME_ID};
	uint32_t clock = given[0].i32;
	struct timespec now;
	if (clock >= sizeof CLOCKS / sizeof *CLOCKS) return error_of(EINVAL);
	int result = clock_gettime(CLOCKS[clock], &now);
	if (result == 0) store64(given[2].i32, nanoseconds(now));
	return answer(result);
}
static uint32_t random_get(Given given) {
	uint32_t left = given[1].i32;
	uint8_t* place = at(given[0].i32, left);
	while (left) {
		uint32_t piece = left < MOST_RANDOM_BYTES ? left : MOST_RANDOM_BYTES;
		if (getentropy(place, piece) != 0) return answer(-1);
		place += piece, left -= piece;
	}
	return 0;
}
static uint32_t proc_exit(Given given) { _exit(given[0].i32); }

typedef struct { const char *module, *name; uint32_t (*answer)(Given given); } Word;
#define WASI(name) {"wasi_snapshot_preview1", #name, name}
static const Word WORDS[] = {
	{"wean", "switch", goes_on_with},
	WASI(args_get), WASI(args_sizes_get), WASI(clock_time_get), WASI(environ_get), WASI(environ_sizes_get), WASI(fd_close),
	WASI(fd_fdstat_get), WASI(fd_filestat_set_size), WASI(fd_prestat_dir_name), WASI(fd_prestat_get), WASI(fd_read),
	WASI(fd_readdir), WASI(fd_seek), WASI(fd_write), WASI(path_create_directory), WASI(path_filestat_get), WASI(path_link),
	WASI(path_open), WASI(path_readlink), WASI(path_remove_directory), WASI(path_rename), WASI(path_unlink_file),
	WASI(proc_exit), WASI(random_get)};

static wasm_trap_t* called(void* word, wasmtime_caller_t* caller, wasmtime_val_raw_t* values, size_t count) {
	(void)caller;
	uint32_t result = ((const Word*)word)->answer(values);
	if (count) values[0].i32 = result;
	return NULL;
}

// --- the commands ---

static bool same(const wasm_name_t* name, const char* text) { return name->size == strlen(text) && !memcmp(name->data, text, name->size); }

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

// The functions and the memory that the module imports.
static void provide(void) {
	linker = wasmtime_linker_new(engine);
	wasm_importtype_vec_t imports;
	wasmtime_module_imports(module, &imports);
	wasmtime_context_t* context = wasmtime_store_context(wasmtime_store_new(engine, NULL, NULL));
	for (size_t i = 0; i < imports.size; i++) {
		const wasm_name_t *from = wasm_importtype_module(imports.data[i]), *name = wasm_importtype_name(imports.data[i]);
		const wasm_externtype_t* type = wasm_importtype_type(imports.data[i]);
		if (wasm_externtype_kind(type) == WASM_EXTERN_MEMORY) {
			check(wasmtime_sharedmemory_new(engine, wasm_externtype_as_memorytype_const(type), &memory), "the memory");
			wasmtime_extern_t item = {.kind = WASMTIME_EXTERN_SHAREDMEMORY, .of.sharedmemory = memory};
			check(wasmtime_linker_define(linker, context, from->data, from->size, name->data, name->size, &item), "the memory");
			continue;
		}
		const Word* word = NULL;
		for (size_t at_ = 0; at_ < sizeof WORDS / sizeof *WORDS; at_++)
			if (same(from, WORDS[at_].module) && same(name, WORDS[at_].name)) word = &WORDS[at_];
		if (word) check(wasmtime_linker_define_func_unchecked(linker, from->data, from->size, name->data, name->size,
			wasm_externtype_as_functype_const(type), called, (void*)word, NULL), word->name);
		// what is missing is said when the program begins
	}
	if (!memory) stop("the program imports no memory", "");
}

static void run(const char* program) {
	make_engine();
	check(wasmtime_module_deserialize_file(engine, program, &module), program);
	for (int i = 0; i < FOLDER_COUNT; i++) {
		int folder = open(FOLDERS[i], O_RDONLY | O_DIRECTORY);
		if (folder < 0) stop(FOLDERS[i], strerror(errno));
		if (folder == FIRST_FOLDER + i) continue;
		dup2(folder, FIRST_FOLDER + i);
		close(folder);
	}
	provide();
	// a closed pipe is an error of the call
	signal(SIGPIPE, SIG_IGN);
	new_stack();
	for (;;) pause();
}

static void compile(const char* source, const char* target) {
	make_engine();
	FILE* file = fopen(source, "rb");
	struct stat state;
	if (!file || fstat(fileno(file), &state) != 0) stop(source, strerror(errno));
	uint8_t* bytes = room(state.st_size + 1);
	if (fread(bytes, 1, state.st_size, file) != (size_t)state.st_size) stop(source, "not read to its end");
	fclose(file);
	check(wasmtime_module_new(engine, bytes, state.st_size, &module), source);
	wasm_byte_vec_t code;
	check(wasmtime_module_serialize(module, &code), source);
	// a program that still runs keeps the file it has
	char beside[PATH_MAX];
	snprintf(beside, sizeof beside, "%s.%d", target, (int)getpid());
	file = fopen(beside, "wb");
	if (!file || fwrite(code.data, 1, code.size, file) != code.size || fclose(file) != 0 || rename(beside, target) != 0) stop(target, strerror(errno));
}

int main(int count, char** words) {
	if (count == 4 && !strcmp(words[1], "compile")) compile(words[2], words[3]);
	else if (count >= 4 && !strcmp(words[1], "run")) {
		arguments = words + 3, argument_count = count - 3;
		run(words[2]);
	} else {
		fputs("usage: host compile <program.wasm> <program.cwasm> | host run <program.cwasm> <name> [<argument>…]\n", stderr);
		return USAGE;
	}
	return EXIT_SUCCESS;
}
