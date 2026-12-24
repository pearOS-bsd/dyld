/* SPDX-License-Identifier: BSD-2-Clause */
/* plugin.dylib: opened with dlopen */
#include <stdio.h>
extern int a_value(void);
__thread int b_tls = 5;
int b_value(void) { return a_value() + b_tls; }
__attribute__((weak)) int weak_pick(void) { return 2; }
int b_pick(void) { return weak_pick(); }
__attribute__((constructor)) static void b_init(void) { printf("init plugin\n"); }
__attribute__((destructor)) static void b_fini(void) { printf("fini plugin\n"); }
