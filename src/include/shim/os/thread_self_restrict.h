/* SPDX-License-Identifier: BSD-2-Clause */
/* os/thread_self_restrict.h (JIT write protection of Apple silicon) is not among the open sources; x86_64 does not have it */
static inline int os_thread_self_restrict_rwx_is_supported(void) { return 0; }
static inline void os_thread_self_restrict_rwx_to_rw(void) {}
static inline void os_thread_self_restrict_rwx_to_rx(void) {}
