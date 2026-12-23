#!/bin/sh
# SPDX-License-Identifier: BSD-2-Clause
# usage: sh tools/sdk/libcxx-headers.sh [WORK]   -> WORK/llvm-libcxx (libc++, libc++abi and libunwind headers of LLVM, Apache-2.0 with LLVM exceptions, only those
# folders) and WORK/libcxx-cfg/{__config_site,__assertion_handler} (the files LLVM's own build would generate).  Used by build-dyld.sh and Security's securityd.
W="${1:-/root/oss}"; C=$W/libcxx-cfg
[ -d $W/llvm-libcxx ] || git clone -q --depth 1 --filter=blob:none --sparse --branch llvmorg-21.1.8 https://github.com/llvm/llvm-project $W/llvm-libcxx || exit 1
[ ! -d $W/llvm-libcxx/.git ] || git -C $W/llvm-libcxx sparse-checkout set libcxx/include libcxx/vendor libcxxabi/include libunwind/include || exit 1
mkdir -p $C
cat > $C/__config_site <<'S'
#ifndef _LIBCPP___CONFIG_SITE
#define _LIBCPP___CONFIG_SITE
#define _LIBCPP_ABI_VERSION 1
#define _LIBCPP_ABI_NAMESPACE __1
#define _LIBCPP_ABI_FORCE_ITANIUM 0
#define _LIBCPP_ABI_FORCE_MICROSOFT 0
#define _LIBCPP_HAS_THREADS 1
#define _LIBCPP_HAS_MONOTONIC_CLOCK 1
#define _LIBCPP_HAS_TERMINAL 1
#define _LIBCPP_HAS_MUSL_LIBC 0
#define _LIBCPP_HAS_THREAD_API_PTHREAD 1
#define _LIBCPP_HAS_THREAD_API_EXTERNAL 0
#define _LIBCPP_HAS_THREAD_API_WIN32 0
#define _LIBCPP_HAS_THREAD_API_C11 0
#define _LIBCPP_HAS_VENDOR_AVAILABILITY_ANNOTATIONS 0
#define _LIBCPP_HAS_FILESYSTEM 1
#define _LIBCPP_HAS_RANDOM_DEVICE 1
#define _LIBCPP_HAS_LOCALIZATION 1
#define _LIBCPP_HAS_UNICODE 1
#define _LIBCPP_HAS_WIDE_CHARACTERS 1
#define _LIBCPP_HAS_TIME_ZONE_DATABASE 0
#define _LIBCPP_INSTRUMENTED_WITH_ASAN 0
#define _LIBCPP_PSTL_BACKEND_SERIAL
#define _LIBCPP_HARDENING_MODE_DEFAULT _LIBCPP_HARDENING_MODE_NONE
#endif
S
cp $W/llvm-libcxx/libcxx/vendor/llvm/default_assertion_handler.in $C/__assertion_handler
