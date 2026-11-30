/* SPDX-License-Identifier: BSD-2-Clause */
/* os/alloc_once_private.h is not among the open sources; libplatform's os/alloc_once_impl.h (private/os) declares what libpthread uses of it */
#define __OS_ALLOC_INDIRECT__
#include <os/alloc_once_impl.h>
#undef __OS_ALLOC_INDIRECT__
/* the key of libpthread's once-allocated globals (only pthread_atfork's use in a process with a libSystem; dyld has none) */
#ifndef OS_ALLOC_ONCE_KEY_LIBSYSTEM_PTHREAD
#define OS_ALLOC_ONCE_KEY_LIBSYSTEM_PTHREAD 1
#endif
