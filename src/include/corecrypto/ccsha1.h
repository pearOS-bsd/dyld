/* SPDX-License-Identifier: BSD-2-Clause */
#pragma once
#include <corecrypto/ccdigest.h>
#ifdef __cplusplus
extern "C" {
#endif
#define CCSHA1_OUTPUT_SIZE 20
const struct ccdigest_info *ccsha1_di(void);
#ifdef __cplusplus
}
#endif
