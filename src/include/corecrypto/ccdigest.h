/* SPDX-License-Identifier: BSD-2-Clause */
/*
 * The digest calls dyld makes, written for pearOS from dyld's use of them.  Apple's corecrypto and its headers are not open source (Internal Use License) and
 * are not used.  The layout of the context is private to this implementation (src/digest.c): only dyld, built with this header, sees it.
 */
#ifndef PEAR_CCDIGEST_H
#define PEAR_CCDIGEST_H
#include <stddef.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
struct ccdigest_info {
	size_t output_size;
	int kind;		/* 1: SHA-1, 256, 384 */
};
struct ccdigest_ctx { uint64_t opaque[32]; };	/* holds any of the three states; checked in digest.c */
typedef struct ccdigest_ctx *ccdigest_ctx_t;
#define ccdigest_di_decl(di, name) struct ccdigest_ctx name##_storage; ccdigest_ctx_t name = &name##_storage
#define ccdigest_di_clear(di, name) __builtin_memset((name), 0, sizeof(struct ccdigest_ctx))
void ccdigest_init(const struct ccdigest_info *di, ccdigest_ctx_t ctx);
void ccdigest_update(const struct ccdigest_info *di, ccdigest_ctx_t ctx, size_t len, const void *data);
void ccdigest_final(const struct ccdigest_info *di, ccdigest_ctx_t ctx, unsigned char *digest);
#ifdef __cplusplus
}
#endif
#endif
