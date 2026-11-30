/* SPDX-License-Identifier: BSD-2-Clause */
/* The digests dyld asks of corecrypto, over FreeBSD's SHA code (upstream/freebsd-sha). */
#include <corecrypto/ccsha1.h>
#include <corecrypto/ccsha2.h>
#include "sha1.h"
#include "sha256.h"
#include "sha384.h"

union state { struct sha1_ctxt s1; SHA256_CTX s256; SHA384_CTX s384; };
_Static_assert(sizeof(union state) <= sizeof(struct ccdigest_ctx), "struct ccdigest_ctx is too small");

const struct ccdigest_info *ccsha1_di(void) { static const struct ccdigest_info di = { 20, 1 }; return &di; }
const struct ccdigest_info *ccsha256_di(void) { static const struct ccdigest_info di = { 32, 256 }; return &di; }
const struct ccdigest_info *ccsha384_di(void) { static const struct ccdigest_info di = { 48, 384 }; return &di; }

void
ccdigest_init(const struct ccdigest_info *di, ccdigest_ctx_t ctx)
{
	union state *s = (union state *)ctx;
	if (di->kind == 1) sha1_init(&s->s1);
	else if (di->kind == 256) SHA256_Init(&s->s256);
	else SHA384_Init(&s->s384);
}

void
ccdigest_update(const struct ccdigest_info *di, ccdigest_ctx_t ctx, size_t len, const void *data)
{
	union state *s = (union state *)ctx;
	if (di->kind == 1) sha1_loop(&s->s1, data, len);
	else if (di->kind == 256) SHA256_Update(&s->s256, data, len);
	else SHA384_Update(&s->s384, data, len);
}

void
ccdigest_final(const struct ccdigest_info *di, ccdigest_ctx_t ctx, unsigned char *digest)
{
	union state *s = (union state *)ctx;
	if (di->kind == 1) { sha1_pad(&s->s1); sha1_result(&s->s1, (char *)digest); }
	else if (di->kind == 256) SHA256_Final(digest, &s->s256);
	else SHA384_Final(digest, &s->s384);
}

void cc_clear(size_t len, void *dst) { __builtin_memset(dst, 0, len); __asm__ volatile("" : : "r"(dst) : "memory"); }
