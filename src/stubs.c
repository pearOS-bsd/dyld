/* SPDX-License-Identifier: BSD-2-Clause */
/*
 * What dyld links from parts of Apple's system that are not open source (AMFI, sandbox, vouchers, CrashReporter) and the few C functions the static libraries
 * of the open sources do not give.  Written for pearOS from dyld's use of them.
 */
#include <errno.h>
#include <stdarg.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include <mach/mach.h>
#include <mach/mach_init.h>
#include <mach/vm_map.h>
#include <_simple.h>
#include <CrashReporterClient.h>

struct crashreporter_annotations_t gCRAnnotations;

/*
 * AMFI: what libamfi's amfi_check_dyld_policy_self does, the question to the kernel: __mac_syscall("AMFI", 90, {input, &output}).  The kernel decides what a
 * process may do (DYLD_* variables, interposing, @-paths), as on a Mac: darwinator answers as the Mac's kernel, and restricts what System Integrity
 * Protection restricts.  A kernel without that call leaves a set-uid or set-gid program nothing and another one everything.
 */
extern int __mac_syscall(const char *policy, int call, void *arg);
int
amfi_check_dyld_policy_self(uint64_t input_flags, uint64_t *output_flags)
{
	struct { uint64_t input; uint64_t *output; } arg = { input_flags, output_flags };
	*output_flags = 0;
	int r = __mac_syscall("AMFI", 90, &arg);
	if (r != 0) *output_flags = issetugid() ? 0 : 0x3ff;
	return 0;
}

/* no sandbox on pearOS: 0 is "allowed" */
int sandbox_check(int pid, const char *operation, int type, ...) { (void)pid; (void)operation; (void)type; return 0; }

/* vouchers (importance donation of Mach messages): none */
boolean_t voucher_mach_msg_set(mach_msg_header_t *msg) { (void)msg; return 0; }
voucher_mach_msg_state_t voucher_mach_msg_adopt(mach_msg_header_t *msg) { (void)msg; return 0; }
void voucher_mach_msg_revert(voucher_mach_msg_state_t state) { (void)state; }
int _kernelrpc_mach_voucher_extract_attr_recipe(unsigned voucher, unsigned key, void *recipe, unsigned *size) { (void)voucher; (void)key; (void)recipe; (void)size; return KERN_FAILURE; }

/* dyld has one thread and no cancellation */
void _pthread_exit_if_canceled(int error) { (void)error; }

/* libdyld's call, made by ProcessAtlas: without it the atlas reads the shared cache from its file */
const void *_dyld_get_shared_cache_range(size_t *length) { if (length) *length = 0; return 0; }

/* the few allocations of the Libc functions (opendir, strdup, calloc in mach_o): whole pages, size kept in front */
void *
malloc(size_t n)
{
	vm_address_t a = 0;
	if (n > SIZE_MAX - 32 || vm_allocate(mach_task_self(), &a, n + 16, VM_FLAGS_ANYWHERE) != KERN_SUCCESS) { errno = ENOMEM; return 0; }
	*(size_t *)a = n + 16;
	return (void *)(a + 16);
}
void free(void *p) { if (p) { vm_address_t a = (vm_address_t)p - 16; vm_deallocate(mach_task_self(), a, *(size_t *)a); } }
void *calloc(size_t n, size_t size) { if (size && n > SIZE_MAX / size) { errno = ENOMEM; return 0; } return malloc(n * size); }	/* fresh pages are zero */
void *
reallocf(void *p, size_t n)
{
	void *q = malloc(n);
	if (q && p) { size_t old = *(size_t *)((char *)p - 16) - 16; memcpy(q, p, old < n ? old : n); }
	free(p);
	return q;
}

int
asprintf(char **out, const char *format, ...)
{
	_SIMPLE_STRING s = _simple_salloc();
	va_list ap;
	va_start(ap, format);
	int r = s ? _simple_vsprintf(s, format, ap) : -1;
	va_end(ap);
	*out = 0;
	if (!r) { size_t n = strlen(_simple_string(s)); if ((*out = malloc(n + 1))) { memcpy(*out, _simple_string(s), n + 1); r = (int)n; } else r = -1; }
	else r = -1;
	if (s) _simple_sfree(s);
	return r;
}

static int fd_of(FILE *f) { return f == stdout ? 1 : 2; }
int fputc(int c, FILE *f) { unsigned char b = (unsigned char)c; return write(fd_of(f), &b, 1) == 1 ? b : -1; }

static unsigned long long
number(const char *s, char **end, int base)
{
	unsigned long long v = 0;
	const char *p = s;
	int any = 0, minus = 0, d;
	while (*p == ' ' || (*p >= '\t' && *p <= '\r')) p++;
	if (*p == '+' || *p == '-') minus = *p++ == '-';
	if ((base == 0 || base == 16) && p[0] == '0' && (p[1] == 'x' || p[1] == 'X')) { p += 2; base = 16; }
	else if (base == 0) base = p[0] == '0' ? 8 : 10;
	for (;; p++) {
		d = *p >= '0' && *p <= '9' ? *p - '0' : *p >= 'a' && *p <= 'z' ? *p - 'a' + 10 : *p >= 'A' && *p <= 'Z' ? *p - 'A' + 10 : 99;
		if (d >= base) break;
		any = 1;
		if (v > (~0ULL - (unsigned)d) / (unsigned)base) { errno = ERANGE; v = ~0ULL; } else v = v * (unsigned)base + (unsigned)d;
	}
	if (end) *end = (char *)(any ? p : s);
	return minus ? 0 - v : v;
}
unsigned long long strtoull(const char *s, char **end, int base) { return number(s, end, base); }
unsigned long strtoul(const char *s, char **end, int base) { return (unsigned long)number(s, end, base); }

int __toupper(int c) { return c >= 'a' && c <= 'z' ? c - 'a' + 'A' : c; }

unsigned int
arc4random(void)
{
	unsigned int v = 0;
	extern int getentropy(void *, size_t);
	getentropy(&v, sizeof v);
	return v;
}

int uuid_is_null(const unsigned char u[16]) { for (int i = 0; i < 16; i++) if (u[i]) return 0; return 1; }
void
uuid_unparse_upper(const unsigned char u[16], char out[37])
{
	static const char hex[] = "0123456789ABCDEF";
	int j = 0;
	for (int i = 0; i < 16; i++) { if (i == 4 || i == 6 || i == 8 || i == 10) out[j++] = '-'; out[j++] = hex[u[i] >> 4]; out[j++] = hex[u[i] & 15]; }
	out[j] = 0;
}

/* std::__1::__hash_memory(void const*, unsigned long) of libc++'s ABI (FNV-1a: the value only has to agree within this process) */
size_t pear_hash_memory(const void *key, size_t len) __asm__("__ZNSt3__113__hash_memoryEPKvm");
size_t
pear_hash_memory(const void *key, size_t len)
{
	const unsigned char *p = key;
	size_t h = 0xcbf29ce484222325ull;
	while (len--) { h ^= *p++; h *= 0x100000001b3ull; }
	return h;
}

void explicit_bzero(void *p, size_t n) { memset(p, 0, n); __asm__ volatile("" : : "r"(p) : "memory"); }
int toupper(int c) { return __toupper(c); }

/*
 * libpthread's thread creation, join and cancellation come into the link with pthread.c (dyld only needs _pthread_set_self).  dyld never creates a thread:
 * what they refer to traps if it were ever reached.
 */
#define NEVER(name) void pear_never_##name(void) __asm__("_" #name); void pear_never_##name(void) { __builtin_trap(); }
NEVER(_os_semaphore_dispose)
NEVER(_pthread_atomic_xchg_ptr)
NEVER(_pthread_joiner_prepost_wake)
NEVER(_pthread_markcancel_if_canceled)
NEVER(_pthread_qos_class_encode_workqueue)
NEVER(_pthread_set_main_qos)
NEVER(_pthread_setcancelstate_exit)
NEVER(pthread_join)
NEVER(start_wqthread)
NEVER(thread_start)
