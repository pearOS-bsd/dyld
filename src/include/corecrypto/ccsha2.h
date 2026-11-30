/* SPDX-License-Identifier: BSD-2-Clause */
#pragma once
#include <corecrypto/ccdigest.h>
#ifdef __cplusplus
extern "C" {
#endif
#define CCSHA256_OUTPUT_SIZE 32
#define CCSHA384_OUTPUT_SIZE 48
const struct ccdigest_info *ccsha256_di(void);
const struct ccdigest_info *ccsha384_di(void);
#ifdef __cplusplus
}
#endif
