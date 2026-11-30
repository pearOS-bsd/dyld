#!/bin/sh
# SPDX-License-Identifier: BSD-2-Clause
#   sh tools/dyldcheck/build.sh OUTDIR  ->  OUTDIR/dyldcheck (Mach-O x86_64, built with clang and ld64.lld of llvm21; no Apple SDK)
set -e
H="$(cd "$(dirname "$0")" && pwd)"; O="${1:-$H/out}"; mkdir -p "$O"
LLD=$(ls /usr/local/llvm*/bin/ld64.lld | tail -1)
cc --target=x86_64-apple-macosx12.0 -O1 -ffreestanding -fno-builtin -fno-stack-protector -c "$H/dyldcheck.c" -o "$O/dyldcheck.o"
"$LLD" -arch x86_64 -platform_version macos 12.0 12.0 -e _main -o "$O/dyldcheck" "$O/dyldcheck.o" -L"$H" -lSystem
rm "$O/dyldcheck.o"
