#!/bin/sh
# SPDX-License-Identifier: BSD-2-Clause (our script; the sources it compiles are Apple open source, fetched by fetch-sources.sh)
# The static libraries dyld links (Apple's build puts them in usr/local/lib/dyld/*.a), the "dyld" variants of the open sources:
#   sourced by build-dyld.sh after the compile; uses $W $CC $CFL $OBJ and makes $OBJ/lib*.a (archives: the link takes only what it needs)
L=$OBJ/libs; mkdir -p $L
lib() {	# name "flags" files...
	n=$1; fl=$2; shift 2; mkdir -p $L/$n
	cat > $L/$n/cc.sh <<CC1
o=$L/$n/\$(echo \${1#$W/} | tr / _).o
case \$1 in *.s) $CC $ASFL $fl -c \$1 -o \$o 2>\$o.err ;; *) $CC $CFL -std=gnu11 $fl -c \$1 -o \$o 2>\$o.err ;; esac && rm \$o.err
CC1
	echo "$@" | xargs -n 1 -P $(sysctl -n hw.ncpu) sh $L/$n/cc.sh
	/usr/local/llvm21/bin/llvm-ar rcs $OBJ/lib$n.a $L/$n/*.o 2>/dev/null
	echo "lib$n: $(ls $L/$n/*.o 2>/dev/null | wc -l | tr -d ' ') objects, $(ls $L/$n/*.err 2>/dev/null | wc -l | tr -d ' ') failed"
}
ASFL=$(echo "$CFL" | sed -e "s/-include [^ ]*dyld_prelude.h//" -e "s/-Os//")

# libplatform, the "dyld" build of libplatform.xcconfig
P=$W/libplatform
lib platform "-DVARIANT_DYLD=1 -DVARIANT_NO_RESOLVERS=1 -DVARIANT_STATIC=1 -DPRIVATE=1 -I$P/private -I$P/include -I$P/internal -I$P/src -I$P/src/os -I$P/src/os/resolver -ffreestanding -include stdatomic.h" \
	$(ls $P/src/string/generic/*.c $P/src/simple/string_io.c $P/src/simple/getenv.c $P/src/os/lock.c $P/src/os/atomic.c $P/src/atomics/init.c 2>/dev/null) $(ls $P/src/atomics/x86_64/* $P/src/string/x86_64/* 2>/dev/null)

# Libc, the files VARIANT_DYLD_INCLUDE of xcodescripts/variants.xcconfig names, with its macros
C=$W/Libc
# libc-features.h, as Libc's build makes it from Platforms/<platform>/Makefile.inc
mkdir -p $L/features
env ARCHS=x86_64 VARIANT_PLATFORM_NAME=macosx PLATFORM_NAME=macosx SRCROOT=$C DERIVED_FILES_DIR=$L/features perl $C/xcodescripts/generate_features.pl >/dev/null || echo "generate_features failed"
names=$(sed -n 's/^VARIANT_DYLD_INCLUDE_[a-z0-9_]* *= *//p' $C/xcodescripts/variants.xcconfig | tr ' ' '\n' | grep -E '\.(c|s)$' | sort -u)
files=""; for f in $names; do p=$(find $C -name $f -not -path "*/arm*" -not -path "*/tests/*" | head -1); [ -n "$p" ] && files="$files $p"; done
lib c "-UBUILDING_VARIANT -DVARIANT_STATIC -DVARIANT_CANCELABLE -DVARIANT_DARWINEXTSN -DLIBC_NO_LIBCRASHREPORTERCLIENT -U__DARWIN_NON_CANCELABLE -D__DARWIN_NON_CANCELABLE=0 -DPRIVATE=1 -D_LIBC_NO_FEATURE_VERIFICATION -Ddd_fd=__dd_fd -Ddd_loc=__dd_loc -Ddd_size=__dd_size -Ddd_buf=__dd_buf -Ddd_len=__dd_len -Ddd_seek=__dd_seek -Ddd_flags=__dd_flags -Ddd_lock=__dd_lock -Ddd_td=__dd_td -I$L/features/x86_64 -I$C/include -I$C -I$C/fbsdcompat -include $C/fbsdcompat/_fbsd_compat_.h -I$W/libdispatch/src/BlocksRuntime -I$C/gen -I$C/gen/FreeBSD -I$C/stdlib/FreeBSD -I$C/darwin -I$C/fbsdcompat -I$C/locale -I$C/locale/FreeBSD -I$P/private -I$W/libpthread/private" $files
