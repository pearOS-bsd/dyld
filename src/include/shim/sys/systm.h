/* SPDX-License-Identifier: BSD-2-Clause */
/* what upstream/freebsd-sha/sha1.c includes of FreeBSD (BYTE_ORDER comes with <sys/types.h>) */
#include <string.h>
_Static_assert(BYTE_ORDER == LITTLE_ENDIAN, "byte order of the target");
