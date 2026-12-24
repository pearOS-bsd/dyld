/* SPDX-License-Identifier: BSD-2-Clause */
/* insert.dylib: for DYLD_INSERT_LIBRARIES, interposes a_value */
#include <stdio.h>
extern int a_value(void);
static int my_value(void) { return 1000; }
__attribute__((used, section("__DATA,__interpose"))) static struct { const void *n, *o; } tab = { (const void *)my_value, (const void *)a_value };
__attribute__((constructor)) static void i_init(void) { printf("init insert\n"); }
