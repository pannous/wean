#include <math.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

uint8_t next8(uint8_t x) { return x + 1; }
uint16_t next16(uint16_t x) { return x + 1; }
uint32_t next32(uint32_t x) { return x + 1; }
uint64_t next64(uint64_t x) { return x + 1; }
size_t next_size(size_t x) { return x + 1; }
uint8_t negated8(uint8_t x) { return -x; }
uint64_t negated64(uint64_t x) { return -x; }
uint8_t is_even(uint64_t x) { return x % 2 == 0; }
double root(double x) { return sqrt(x); }
float half(float x) { return x / 2; }
double scaled(uint32_t times, double x, uint8_t negative, float y) { return (negative ? -1 : 1) * times * x + y; }
uint32_t code_after(uint32_t c) { return c + 1; }
uint64_t eight(uint64_t a, uint64_t b, uint64_t c, uint64_t d, uint64_t e, uint64_t f, uint64_t g, uint64_t h) {
	return a + 10 * (b + 10 * (c + 10 * (d + 10 * (e + 10 * (f + 10 * (g + 10 * h))))));
}
static uint64_t kept;
uint64_t keep(uint64_t x) { uint64_t before = kept; kept = x; return before; }

// what wean refuses, for it is no matter of a few numbers
void* same_text(void* text) { return text; }
uint64_t nine(uint64_t a, uint64_t b, uint64_t c, uint64_t d, uint64_t e, uint64_t f, uint64_t g, uint64_t h, uint64_t i) { return i; }
