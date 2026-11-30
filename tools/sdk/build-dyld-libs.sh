#!/bin/sh
# SPDX-License-Identifier: BSD-2-Clause (our script; the sources it compiles are Apple open source, fetched by fetch-sources.sh)
# The static libraries dyld links (Apple's build puts them in usr/local/lib/dyld/*.a), the "dyld" variants of the open sources:
#   sourced by build-dyld.sh after the compile; uses $W $CC $CFL $OBJ and makes $OBJ/lib*.a (archives: the link takes only what it needs)
L=$OBJ/libs; mkdir -p $L
lib() {	# name "flags" files...
	n=$1; fl=$2; shift 2; mkdir -p $L/$n
	cat > $L/$n/cc.sh <<CC1
o=$L/$n/\$(echo \${1#$W/} | tr / _).o
case \$1 in *.s) $CC $ASFL $(echo "$fl" | sed 's/-include [^ ]*//g') -c \$1 -o \$o 2>\$o.err ;; *) $CC $CFL -std=gnu11 $fl -c \$1 -o \$o 2>\$o.err ;; esac && rm \$o.err
CC1
	echo "$@" | xargs -n 1 -P $(sysctl -n hw.ncpu) sh $L/$n/cc.sh
	/usr/local/llvm21/bin/llvm-ar rcs $OBJ/lib$n.a $L/$n/*.o 2>/dev/null
	echo "lib$n: $(ls $L/$n/*.o 2>/dev/null | wc -l | tr -d ' ') objects, $(ls $L/$n/*.err 2>/dev/null | wc -l | tr -d ' ') failed"
}
# the libraries are compiled as Apple's own build does: old C is accepted (a wrong guess shows at the link as an undefined symbol)
CFL="$CFL -Wno-int-conversion -Wno-implicit-function-declaration -Wno-implicit-int -Wno-incompatible-pointer-types -Wno-incompatible-function-pointer-types -DLONG_BIT=64"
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
lib c "-UBUILDING_VARIANT -DVARIANT_STATIC -DVARIANT_CANCELABLE -DVARIANT_DARWINEXTSN -DLIBC_NO_LIBCRASHREPORTERCLIENT -U__DARWIN_NON_CANCELABLE -D__DARWIN_NON_CANCELABLE=0 -DPRIVATE=1 -D_LIBC_NO_FEATURE_VERIFICATION -Ddd_fd=__dd_fd -Ddd_loc=__dd_loc -Ddd_size=__dd_size -Ddd_buf=__dd_buf -Ddd_len=__dd_len -Ddd_seek=__dd_seek -Ddd_flags=__dd_flags -Ddd_lock=__dd_lock -Ddd_td=__dd_td -I$L/features/x86_64 -I$C/include -I$C -I$C/fbsdcompat -include $C/fbsdcompat/_fbsd_compat_.h -I$W/libdispatch/src/BlocksRuntime -I$C/gen -I$C/gen/FreeBSD -I$C/stdlib/FreeBSD -I$C/darwin -I$C/fbsdcompat -I$C/locale -I$C/locale/FreeBSD -I$P/private -I$W/libpthread/private -I$W/libmalloc/private -I$C/stdtime/FreeBSD -include mach/sync_policy.h" $files

# libsyscall (xnu): the system call stubs generated from syscalls.master, the Mach traps, the wrappers and the Mach library with its MIG user code
X=$W/xnu; Y=$X/libsyscall; G=$L/gen; rm -rf $G; mkdir -p $G/sys $G/mig
env ARCHS=x86_64 perl $Y/xcodescripts/create-syscalls.pl $X/bsd/kern/syscalls.master $Y/custom $Y/Platforms MacOSX $G/sys >/dev/null || echo "create-syscalls failed"
# as mach_install_mig.sh: mach_port, mach_vm, task, thread_act, vm_map are built WITHOUT LIBSYSCALL_INTERFACE (their routines get the _kernelrpc_ prefix, the
# wrappers in mach/*.c give the public names) and their headers are mach/<name>_internal.h
mkdir -p $G/include/mach
for d in $Y/mach/*.defs; do
	n=$(basename $d .defs); iface=-DLIBSYSCALL_INTERFACE=1; hdr=$G/mig/$n.h
	case $n in mach_port|mach_vm|task|thread_act|vm_map) iface=; hdr=$G/include/mach/${n}_internal.h ;; esac
	cc -E -x c -undef -D__MIGCOM__ -D__x86_64__ -D__LP64__ -DKERNEL_USER=1 $iface -DMACH_KERNEL_PRIVATE=0 -nostdinc -I$I -I$X/osfmk $d 2>/dev/null | (cd $G/mig && $W/build/mig/migcom -header $hdr -user $G/mig/${n}User.c -server /dev/null -sheader /dev/null >/dev/null 2>&1) || echo "mig failed: $n"
done
# sys/syscall.h of exactly this syscalls.master (xnu's own generator)
mkdir -p $G/include/sys; (cd $G/include/sys && sh $X/bsd/kern/makesyscalls.sh $X/bsd/kern/syscalls.master header >/dev/null 2>&1); [ -s $G/include/sys/syscall.h ] || echo "syscall.h not generated"
YF="-I$G/include -I$Y/os -I$Y/wrappers/spawn -I$G/include/mach -DPRIVATE=1 -DLIBSYSCALL_INTERFACE=1 -DVARIANT_DYLD=1 -DNO_SYSCALL_LEGACY -I$G/sys -I$Y/mach -I$Y/wrappers -I$Y -I$X/osfmk -I$X/bsd -I$W/libplatform/private -I$W/libplatform/include -I$W/libpthread/private -ffreestanding -include stdatomic.h"
ASFL="$ASFL -I$G/include -I$G/sys -I$Y/custom"
lib syscall "$YF -I$Y/wrappers/libproc" $(ls $G/sys/*.s) $Y/mach/mach_traps.s $Y/wrappers/*.s $(ls $Y/wrappers/unix03/*.c $Y/wrappers/libproc/libproc.c $Y/wrappers/cancelable/open.c $Y/wrappers/cancelable/fcntl.c) $(ls $Y/mach/*.c $Y/wrappers/*.c $Y/custom/*.c $G/mig/*User.c | grep -v -e exclaves -e error_codes)

mkdir -p $I/pthread; cp $W/xnu/bsd/pthread/priority_private.h $W/xnu/bsd/pthread/bsdthread_private.h $W/xnu/bsd/pthread/workqueue_syscalls.h $I/pthread/
# libpthread, its dyld variant (pthread.c, mutex and TSD: _pthread_set_self gives the main thread its TSD, which errno and the MIG reply port need)
T=$W/libpthread
lib pthread "-I$R/src/include/shim -DPTHREAD_STACK_MIN=8192 -D__POSIX_LIB__ -DBSDTHREAD_CTL_WORKQ_ALLOW_KILL=0x1000 -D__PTHREAD_EXPOSE_INTERNALS__ -include $W/libpthread/private/pthread/posix_sched.h -DVARIANT_DYLD=1 -DVARIANT_NO_RESOLVERS=1 -DPRIVATE=1 -D__PTHREAD_BUILDING_PTHREAD__=1 -DPTHREAD_LAYOUT_SPI=1 -I$T/private -I$T/src -I$T/include -I$T/include/pthread -I$W/libmalloc/private -I$T -I$P/private -I$P/include -I$P/internal -I$P/src/os -I$P/src/os/resolver -I$G/include -I$X/libsyscall/os -ffreestanding -include stdatomic.h" $T/src/pthread.c $T/src/pthread_tsd.c $T/src/pthread_mutex.c $T/src/pthread_asm.s
