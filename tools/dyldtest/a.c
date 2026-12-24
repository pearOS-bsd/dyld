/* SPDX-License-Identifier: BSD-2-Clause */
/* liba.dylib: linked by main through @rpath */
#include <stdio.h>
__thread int a_tls = 41;
int a_value(void) { return 7; }
__attribute__((weak)) int weak_pick(void) { return 1; }
__attribute__((constructor)) static void a_init(int argc, const char **argv) { printf("init liba argc %d\n", argc); }
__attribute__((destructor)) static void a_fini(void) { printf("fini liba\n"); }
