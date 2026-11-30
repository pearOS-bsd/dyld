/* SPDX-License-Identifier: BSD-2-Clause */
/* what upstream/freebsd-sha uses of FreeBSD's <sys/endian.h>, for the Mach-O target (little endian) */
#ifndef PEAR_SHIM_ENDIAN_H
#define PEAR_SHIM_ENDIAN_H
#include <stdint.h>
#define _LITTLE_ENDIAN 1234
#define _BIG_ENDIAN 4321
#define _BYTE_ORDER _LITTLE_ENDIAN
static inline uint32_t be32dec(const void *p) { uint32_t v; __builtin_memcpy(&v, p, 4); return __builtin_bswap32(v); }
static inline uint64_t be64dec(const void *p) { uint64_t v; __builtin_memcpy(&v, p, 8); return __builtin_bswap64(v); }
static inline void be32enc(void *p, uint32_t v) { v = __builtin_bswap32(v); __builtin_memcpy(p, &v, 4); }
static inline void be64enc(void *p, uint64_t v) { v = __builtin_bswap64(v); __builtin_memcpy(p, &v, 8); }
#endif
