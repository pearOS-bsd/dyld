/* SPDX-License-Identifier: BSD-2-Clause */
/*
 * dyldtest: what a program sees of the loader, one line a fact.  Built on a Mac (run.sh build), run there with Apple's dyld and on pearOS
 * with each dyld: the output has to be the same.  No addresses or paths of the machine in it.
 */
#include <dlfcn.h>
#include <mach-o/dyld.h>
#include <mach-o/getsect.h>
#include <stdbool.h>
extern bool _dyld_shared_cache_contains_path(const char *);
extern unsigned int dyld_get_active_platform(void);
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

extern int a_value(void);
extern __thread int a_tls;
extern int weak_pick(void);
extern const struct mach_header_64 _mh_execute_header;

static const char *base(const char *p) { const char *s = p ? strrchr(p, '/') : 0; return s ? s + 1 : p ? p : "(null)"; }
static int mine(const char *n) { const char *b = base(n); return !strcmp(b, "liba.dylib") || !strcmp(b, "plugin.dylib") || !strcmp(b, "insert.dylib") || !strcmp(b, "dyldtest"); }
static void added(const struct mach_header *mh, intptr_t slide) { Dl_info i; (void)slide; if (dladdr(mh, &i) && mine(i.dli_fname)) printf("add-image %s\n", base(i.dli_fname)); }
static void removed(const struct mach_header *mh, intptr_t slide) { Dl_info i; (void)slide; if (dladdr(mh, &i) && mine(i.dli_fname)) printf("remove-image %s\n", base(i.dli_fname)); }
static void *thread(void *p) { (void)p; printf("thread tls %d\n", a_tls); a_tls = 99; return 0; }
static void bye(void) { printf("atexit\n"); }

int main(int argc, char **argv, char **envp, char **apple)
{
	char path[1024];
	uint32_t n = sizeof path, small = 1;
	setvbuf(stdout, 0, _IONBF, 0);
	printf("main argc %d\n", argc);
	int has = 0;
	for (int i = 0; apple[i]; i++) if (!strncmp(apple[i], "executable_path=", 16)) has = 1;
	printf("apple[] executable_path %d\n", has);
	printf("env DYLD_INSERT_LIBRARIES %d\n", getenv("DYLD_INSERT_LIBRARIES") != 0);
	atexit(bye);
	printf("a_value %d\n", a_value());
	a_tls++;
	pthread_t t;
	pthread_create(&t, 0, thread, 0);
	pthread_join(t, 0);
	printf("main tls %d\n", a_tls);
	printf("weak main %d\n", weak_pick());
	int r = _NSGetExecutablePath(path, &n);
	printf("NSGetExecutablePath %d %s\n", r, base(path));
	r = _NSGetExecutablePath(path, &small);
	printf("NSGetExecutablePath small %d %d\n", r, small > 1);
	printf("header 0 %d\n", _dyld_get_image_header(0) == (const void *)&_mh_execute_header);
	printf("images > 10 %d\n", _dyld_image_count() > 10);
	_dyld_register_func_for_add_image(added);
	_dyld_register_func_for_remove_image(removed);
	printf("noload before %d\n", dlopen("@rpath/plugin.dylib", RTLD_NOLOAD) != 0);
	dlerror();
	void *h = dlopen("@rpath/plugin.dylib", RTLD_NOW | RTLD_LOCAL);
	printf("dlopen plugin %d\n", h != 0);
	if (!h) { printf("%s\n", dlerror()); return 1; }
	int (*bv)(void) = (int (*)(void))dlsym(h, "b_value");
	printf("b_value %d\n", bv ? bv() : -1);
	int (*bp)(void) = (int (*)(void))dlsym(h, "b_pick");
	printf("weak plugin %d\n", bp ? bp() : -1);
	printf("RTLD_DEFAULT sees local plugin %d\n", dlsym(RTLD_DEFAULT, "b_value") != 0);
	printf("RTLD_NEXT a_value %d\n", dlsym(RTLD_NEXT, "a_value") != 0);
	printf("RTLD_SELF main %d\n", dlsym(RTLD_SELF, "main") != 0);
	printf("RTLD_MAIN_ONLY a_value %d\n", dlsym(RTLD_MAIN_ONLY, "a_value") != 0);
	Dl_info info;
	if (dladdr((void *)bv, &info)) printf("dladdr %s %s %d\n", base(info.dli_fname), info.dli_sname, info.dli_saddr == (void *)bv);
	printf("dladdr stack %d\n", dladdr(&info, &info));
	unsigned long size = 0;
	printf("getsectiondata __TEXT,__text %d\n", getsectiondata(&_mh_execute_header, "__TEXT", "__text", &size) && size > 0);
	printf("preflight good %d bad %d\n", dlopen_preflight("@rpath/plugin.dylib"), dlopen_preflight("/nope.dylib"));
	printf("noload after %d\n", dlopen("@rpath/plugin.dylib", RTLD_NOLOAD) != 0);
	dlclose(h);
	printf("dlclose %d\n", dlclose(h));
	printf("still loaded %d\n", dlopen("@rpath/plugin.dylib", RTLD_NOLOAD) != 0);
	printf("loader_path open %d\n", dlopen("@loader_path/plugin.dylib", RTLD_LAZY) != 0);
	printf("executable_path open %d\n", dlopen("@executable_path/liba.dylib", RTLD_LAZY) != 0);
	printf("leaf name open %d\n", dlopen("plugin.dylib", RTLD_LAZY) != 0);
	void *f = dlopen("/System/Library/Frameworks/Foundation.framework/Foundation", RTLD_NOW);
	printf("Foundation %d NSLog %d\n", f != 0, f && dlsym(f, "NSLog"));
	printf("cache image %d\n", _dyld_shared_cache_contains_path("/usr/lib/libSystem.B.dylib"));
	printf("versions libSystem %d\n", NSVersionOfRunTimeLibrary("System") > 0);
	printf("missing library: ");
	if (!dlopen("/nope/libnope.dylib", RTLD_NOW)) { const char *e = dlerror(); printf("%d\n", e && strstr(e, "libnope.dylib") != 0); }
	printf("missing symbol: ");
	if (!dlsym(RTLD_DEFAULT, "no_such_symbol_at_all")) { const char *e = dlerror(); printf("%d\n", e && strstr(e, "no_such_symbol_at_all") != 0); }
	printf("platform %d\n", dyld_get_active_platform());
	return 0;
}
