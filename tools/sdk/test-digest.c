/* SPDX-License-Identifier: BSD-2-Clause */
/* src/digest.c built natively: the three digests of a 1 MB file, fed in odd pieces.  build-dyld.sh compares them with the system's sha1, sha256, sha384. */
#include <stdio.h>
#include <corecrypto/ccsha1.h>
#include <corecrypto/ccsha2.h>

int
main(int argc, char **argv)
{
	static char buf[1000003];
	for (size_t i = 0; i < sizeof buf; i++) buf[i] = (char)(i * 31 + 7);
	FILE *f = argc > 1 ? fopen(argv[1], "w") : NULL;
	if (!f || fwrite(buf, 1, sizeof buf, f) != sizeof buf || fclose(f)) return 1;
	const struct ccdigest_info *d[3] = { ccsha1_di(), ccsha256_di(), ccsha384_di() };
	for (int k = 0; k < 3; k++) {
		unsigned char out[64];
		ccdigest_di_decl(d[k], c);
		ccdigest_init(d[k], c);
		for (size_t off = 0, n; off < sizeof buf; off += n) { n = sizeof buf - off < 977 ? sizeof buf - off : 977; ccdigest_update(d[k], c, n, buf + off); }
		ccdigest_final(d[k], c, out);
		for (size_t i = 0; i < d[k]->output_size; i++) printf("%02x", out[i]);
		printf("\n");
	}
	return 0;
}
