#!/bin/sh
# SPDX-License-Identifier: BSD-2-Clause (our script; the sources it compiles are Apple open source, APSL-2.0, fetched by fetch-sources.sh)
# usage: run on FreeBSD; needs git, python3, perl, llvm21.  Brings what WORK does not have (fetch-sources.sh, build-migcom.sh, gen-headers.sh, assemble-sdk.sh)
#   sh tools/sdk/build-dyld.sh [WORK [OUT]]   -> WORK/dyld-obj/dyld (a copy as OUT); exit status 0 only when it linked (docs/BUILD-FROM-SOURCE.md)
R=$(cd "$(dirname "$0")/../.." && pwd)	# this repository (src/, upstream/freebsd-sha)
W="${1:-/root/oss}"; OUT="$2"; H="$R/tools/sdk"
# the open sources, migcom and the header tree, as build-open-sdk.sh makes them (kept when the directory already has them)
[ -f $W/sdk/usr/include/stdio.h ] && [ -x $W/build/mig/migcom ] && [ -f $W/dyld/dyld/dyldMain.cpp ] || { sh $H/fetch-sources.sh $W && sh $H/build-migcom.sh $W && sh $H/gen-headers.sh $W/inc && sh $H/assemble-sdk.sh $W; } || exit 1
# this build adds and replaces headers: on a copy of the tree, the ISO's other programs keep theirs
rm -rf $W/dyld-sdk; cp -R $W/sdk $W/dyld-sdk; I=$W/dyld-sdk/usr/include; L=$W/llvm-libcxx/libcxx; C=$W/libcxx-cfg
# the sources only this build needs (not in fetch-sources.sh, which the ISO build runs)
for n in cctools AvailabilityVersions; do [ -d $W/$n ] || git clone -q --depth 1 https://github.com/apple-oss-distributions/$n $W/$n || exit 1; done
# libc++ and libunwind headers of LLVM (Apache-2.0 with LLVM exceptions), only those folders
[ -d $W/llvm-libcxx ] || git clone -q --depth 1 --filter=blob:none --sparse --branch llvmorg-21.1.8 https://github.com/llvm/llvm-project $W/llvm-libcxx || exit 1
git -C $W/llvm-libcxx sparse-checkout set libcxx/include libcxx/vendor libcxxabi/include libunwind/include || exit 1
mkdir -p $I/System/sys $C
cp $W/xnu/bsd/sys/reason.h $I/System/sys/ 2>/dev/null
cp $W/Libc/include/FreeBSD/nl_types.h $I/ 2>/dev/null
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
cp $L/vendor/llvm/default_assertion_handler.in $C/__assertion_handler
# availability: the headers of the tree define the macros in terms of attributes that the open tree cannot resolve; override them with empty ones (placed first in the include path)
mkdir -p $C/avail/os
LIST="SPI_AVAILABLE SPI_DEPRECATED API_AVAILABLE API_UNAVAILABLE API_DEPRECATED API_DEPRECATED_WITH_REPLACEMENT __OSX_DEPRECATED __OSX_AVAILABLE __OSX_AVAILABLE_STARTING __OSX_AVAILABLE_BUT_DEPRECATED __OSX_AVAILABLE_BUT_DEPRECATED_MSG __API_AVAILABLE __API_UNAVAILABLE __API_DEPRECATED __API_DEPRECATED_WITH_REPLACEMENT __API_AVAILABLE_BEGIN __API_AVAILABLE_END __API_DEPRECATED_BEGIN __API_DEPRECATED_END __API_UNAVAILABLE_BEGIN __API_UNAVAILABLE_END __SPI_AVAILABLE __OS_AVAILABILITY __OSX_AVAILABLE_BUT_DEPRECATED_MSG"
for h in Availability.h AvailabilityMacros.h AvailabilityInternal.h os/availability.h; do
  { echo "#include_next <$h>"; for m in $LIST; do echo "#undef $m"; echo "#define $m(...)"; done; echo "#undef __OSX_UNAVAILABLE"; echo "#define __OSX_UNAVAILABLE"; } > $C/avail/$h
done
# headers the open sources do not give: copy what exists, generate sys/syscall.h from syscalls.master, stub the private ones
mkdir -p $I/kern
cp $W/xnu/osfmk/kern/kcdata.h $I/kern/ 2>/dev/null; cp $W/Libc/darwin/libc_private.h $I/ 2>/dev/null
awk '/^[0-9]+[ \t]/ { n=$1; if (match($0,/[{][^}]*[}]/)) { d=substr($0,RSTART,RLENGTH); if (match(d,/[a-z_0-9A-Z]+[(]/)) { nm=substr(d,RSTART,RLENGTH-1); print "#define\tSYS_" nm "\t" n } } }' $W/xnu/bsd/kern/syscalls.master > $I/sys/syscall.h
[ -f $I/sandbox.h ] || echo "/* stub: private header, not in the open sources */" > $I/sandbox.h
mkdir -p $I/os $I/sandbox; cp $W/xnu/libkern/os/base_private.h $I/os/ 2>/dev/null; cp $W/xnu/libsyscall/mach/mach/mach_init.h $I/mach/ 2>/dev/null; [ -f $I/CrashReporterClient.h ] || echo "/* stub: private header, not in the open sources */" > $I/CrashReporterClient.h; [ -f $I/sandbox/private.h ] || echo "/* stub */" > $I/sandbox/private.h; cp $W/xnu/libkern/os/atomic.h $W/xnu/libkern/os/atomic_private.h $W/xnu/libkern/os/atomic_private_arch.h $W/xnu/libkern/os/atomic_private_impl.h $I/os/; cp $W/xnu/bsd/sys/ulock.h $W/xnu/bsd/sys/dirent_private.h $I/sys/; cp $W/xnu/libkern/os/log_private.h $W/xnu/libkern/os/reason_private.h $I/os/; cp $W/xnu/osfmk/mach/sync_policy.h $I/mach/
# the FreeBSD flavour of Libc's xlocale_private.h is C only: add the casts C++ needs
sed -i "" -e "s/struct xlocale_refcounted \*obj = val;/struct xlocale_refcounted *obj = (struct xlocale_refcounted *)val;/" $I/xlocale_private.h 2>/dev/null
# the user side Mach headers of libsyscall (mach/mach.h with mach_init.h, mach_task_self, vm_allocate ...) in place of the kernel ones, os/ headers of libkern, CrashReporterClient
cp -R $W/xnu/libsyscall/mach/mach/*.h $I/mach/ 2>/dev/null
cp $W/xnu/libkern/os/overflow.h $W/xnu/libkern/os/base.h $I/os/ 2>/dev/null
cat > $I/CrashReporterClient.h <<'R'
/* written by build-dyld.sh: Apple's header is not open; the messages go nowhere */
#ifndef PEAR_CRASHREPORTERCLIENT_H
#define PEAR_CRASHREPORTERCLIENT_H
#define CRSetCrashLogMessage(m) ((void)(m))
#define CRSetCrashLogMessage2(m) ((void)(m))
#define CRGetCrashLogMessage() ((const char *)0)
/* os/crashlog_private.h (libplatform) writes into this; defined in dyld/src/stubs.c */
struct crashreporter_annotations_t { const char *message, *message2, *signature, *backtrace; unsigned long long abort_cause; };
#ifdef __cplusplus
extern "C"
#endif
extern struct crashreporter_annotations_t gCRAnnotations;
#endif
R
# the Mach interfaces as libsyscall sees them (LIBSYSCALL_INTERFACE: vm_allocate, vm_deallocate ... are declared; without it vm_map.defs skips them), ahead of the tree's headers
mkdir -p $C/avail/mach
for defs in vm_map mach_vm mach_port task thread_act mach_host; do
  cc -E -x c -undef -D__MIGCOM__ -DKERNEL_USER=1 -DLIBSYSCALL_INTERFACE=1 -DMACH_KERNEL_PRIVATE=0 -nostdinc -I$I -I$W/xnu/osfmk $W/xnu/osfmk/mach/$defs.defs 2>/dev/null | $W/build/mig/migcom -header $C/avail/mach/$defs.h -user /dev/null -server /dev/null -sheader /dev/null >/dev/null 2>&1 || echo "mig failed: $defs"
done
# headers that live elsewhere in the open sources
cp $W/xnu/bsd/sys/csr.h $W/xnu/bsd/sys/fsgetpath.h $W/xnu/bsd/sys/codesign.h $I/System/sys/
cp $W/Libc/stdlib/FreeBSD/atexit.h $I/System/atexit.h; cp $W/Libc/darwin/subsystem.h $I/
mkdir -p $I/mach-o $C/avail/dyld; cp $W/cctools/include/mach-o/ranlib.h $W/cctools/include/mach-o/ldsyms.h $I/mach-o/
cp $W/llvm-libcxx/libunwind/include/mach-o/compact_unwind_encoding.h $I/mach-o/
# the two headers Apple's build generates: the version map (AvailabilityVersions) and the version of the prebuilt loader layout.  The latter is OURS on purpose
# ('pear'): a dyld whose number differs from the one in the cache's PrebuiltLoaderSet ignores those and loads just in time, instead of reading Apple's layout with ours
python3 $W/AvailabilityVersions/availability --preprocess $W/AvailabilityVersions/templates/VersionMap.h $C/avail/dyld/VersionMap.h
# Apple's open AvailabilityVersions (157.2, the latest published) stops at macOS 14.3: a program linked with SDK 15 or 26 got the version set of 14.3 (0x07e70e01), so
# dyld_program_sdk_at_least(dyld_fall_2025_os_versions) and the like answered NO and AppKit stayed in its pre-Liquid-Glass look.  VersionMap-extra.txt holds the rows after 14.3
# (the sets are the constants the macOS 26.7.2 AppKit tests; the macOS column is the release they stand for); they are put before the closing of the table
# ON by default (DYLD_VERSIONMAP_EXTRA=0 builds the old table).  The set is derived from the LC_BUILD_VERSION sdk of the MAIN executable only
# (ProcessConfig::Process::findVersionSetEquivalent, dyld/DyldProcessConfig.cpp): programs linked with SDK <= 14.3 (every program of ours except the Finder, SDK 14.0) get the
# same set as before, programs linked with SDK 14.4 or later (Apple's own SDK 26.7.2 programs of the image: QuickLookUIService, ViewBridgeAuxiliary, Mac apps the user installs)
# now get what a Mac gives them, so AppKit takes the Liquid Glass path in them as it does on a Mac (docs/development/FINDER-PIXEL-DIFF.md 'Glass path in the ISO')
[ "${DYLD_VERSIONMAP_EXTRA:-1}" = 1 ] && { python3 $H/versionmap-extend.py $C/avail/dyld/VersionMap.h $H/VersionMap-extra.txt || exit 1; }
echo "#define PREBUILTLOADER_VERSION 0x70656172" > $C/avail/PrebuiltLoader_version.h
# sandbox: the private interface is not open; there is no sandbox on pearOS (sandbox_check answers "allowed", dyld_stubs)
cat > $I/sandbox/private.h <<'SB'
/* written by build-dyld.sh */
#include <sys/types.h>
enum sandbox_filter_type { SANDBOX_FILTER_NONE, SANDBOX_FILTER_PATH, SANDBOX_FILTER_SYSCALL_NUMBER = 37 };
#define SANDBOX_CHECK_NO_REPORT 0x40000000
#ifdef __cplusplus
extern "C"
#endif
int sandbox_check(pid_t pid, const char *operation, enum sandbox_filter_type type, ...);
SB
mkdir -p $I/System/machine $I/System/i386; cp $W/xnu/osfmk/machine/cpu_capabilities.h $I/System/machine/; cp $W/xnu/osfmk/i386/cpu_capabilities.h $I/System/i386/; cp $W/xnu/osfmk/i386/cpu_capabilities.h $I/i386/; cp $W/xnu/osfmk/machine/cpu_capabilities.h $I/machine/; cp $W/xnu/bsd/sys/commpage.h $W/xnu/bsd/sys/content_protection.h $I/System/sys/; echo "/* stub: launchd private, not open */" > $I/vproc_priv.h; cp $W/xnu/osfmk/kern/cs_blobs.h $I/kern/; mkdir -p $I/System/mach; cp $W/xnu/osfmk/mach/dyld_pager.h $I/System/mach/
# mach-o/loader.h and nlist.h of cctools are newer than xnu's (PLATFORM_VISIONOS, PLATFORM_SEPOS, TOOL_LLD, N_COLD_FUNC ...)
mkdir -p $C/avail/mach-o; cp $W/cctools/include/mach-o/loader.h $W/cctools/include/mach-o/nlist.h $C/avail/mach-o/
# AMFI is not open: only the prototype dyld uses
cat > $C/avail/libamfi.h <<'AM'
/* written by build-dyld.sh: the interface dyld uses of the closed libamfi (dyld defines the flag values itself); amfi_check_dyld_policy_self is in our stubs */
#include <stdint.h>
#ifndef PEAR_LIBAMFI_H
#define PEAR_LIBAMFI_H
/* the values dyld lists for builds without libamfi (DyldDelegates.cpp), and LIBSYSTEM_OVERRIDE, which that list lacks */
enum { AMFI_DYLD_INPUT_PROC_IN_SIMULATOR = 1 << 0, AMFI_DYLD_INPUT_PROC_HAS_RESTRICT_SEG = 1 << 1, AMFI_DYLD_INPUT_PROC_IS_ENCRYPTED = 1 << 2 };
enum { AMFI_DYLD_OUTPUT_ALLOW_AT_PATH = 1 << 0, AMFI_DYLD_OUTPUT_ALLOW_PATH_VARS = 1 << 1, AMFI_DYLD_OUTPUT_ALLOW_CUSTOM_SHARED_CACHE = 1 << 2, AMFI_DYLD_OUTPUT_ALLOW_FALLBACK_PATHS = 1 << 3,
       AMFI_DYLD_OUTPUT_ALLOW_PRINT_VARS = 1 << 4, AMFI_DYLD_OUTPUT_ALLOW_FAILED_LIBRARY_INSERTION = 1 << 5, AMFI_DYLD_OUTPUT_ALLOW_LIBRARY_INTERPOSING = 1 << 6,
       AMFI_DYLD_OUTPUT_ALLOW_EMBEDDED_VARS = 1 << 7, AMFI_DYLD_OUTPUT_ALLOW_DEVELOPMENT_VARS = 1 << 8, AMFI_DYLD_OUTPUT_ALLOW_LIBSYSTEM_OVERRIDE = 1 << 9 };
#endif
#ifdef __cplusplus
extern "C"
#endif
int amfi_check_dyld_policy_self(uint64_t input_flags, uint64_t *output_flags);
AM
# the private availability header: the macros stay empty, like the others (the real one needs every platform attribute)
{ for m in __SPI_AVAILABLE __SPI_DEPRECATED __SPI_DEPRECATED_WITH_REPLACEMENT SPI_AVAILABLE SPI_DEPRECATED __API_AVAILABLE __API_UNAVAILABLE; do echo "#undef $m"; echo "#define $m(...)"; done; } > $C/avail/AvailabilityInternalPrivate.h
cat > $C/dyld_prelude.h <<'P'
/* generated by trydyld.sh: what the assembled header tree lacks (availability macros are empty; fat_arch_64 from the Mach-O format) */
#ifndef DYLD_PRELUDE_H
#define DYLD_PRELUDE_H
#define __OSX_DEPRECATED(...)
#define __OSX_AVAILABLE(...)
#define __OSX_UNAVAILABLE
#define __OSX_AVAILABLE_STARTING(...)
#define __OSX_AVAILABLE_BUT_DEPRECATED(...)
#define __OSX_AVAILABLE_BUT_DEPRECATED_MSG(...)
#define __API_AVAILABLE(...)
#define __API_UNAVAILABLE(...)
#define __API_DEPRECATED(...)
#define __API_DEPRECATED_WITH_REPLACEMENT(...)
#ifndef FAT_MAGIC_64
#define FAT_MAGIC_64 0xcafebabf
#define FAT_CIGAM_64 0xbfbafeca
#ifdef __cplusplus
extern "C" {
#endif
#include <stdint.h>
struct fsid; struct fsobj_id;
#include <fcntl.h>
/* the comm page addresses and CPU bits (xnu, behind PRIVATE) */
#ifndef PRIVATE
#define PRIVATE 1
#include <machine/cpu_capabilities.h>
#undef PRIVATE
#else
#include <machine/cpu_capabilities.h>
#endif
int openbyid_np(struct fsid *, struct fsobj_id *, int);	/* xnu bsd/sys/fsgetpath_private.h */
struct fat_arch_64 { int32_t cputype; int32_t cpusubtype; uint64_t offset; uint64_t size; uint32_t align; uint32_t reserved; };
#ifdef __cplusplus
}
#endif
#endif
#endif
P
RES=$(ls -d /usr/local/llvm21/lib/clang/*/include | tail -1); CXX=/usr/local/llvm21/bin/clang++
cd $W/dyld || exit 1
FL="--target=x86_64-apple-macosx14.0 -std=c++20 -nostdinc -nostdinc++ -isystem $C/avail -isystem $C -isystem $L/include -isystem $W/llvm-libcxx/libcxxabi/include -isystem $RES -isystem $I -include $C/dyld_prelude.h -I$W/dyld -Ilsl -I$W/libplatform/private -I$W/xnu/libsyscall/wrappers/libproc -Idyld -Icommon -Iinclude -Iinclude/mach-o -Imach_o -Imach_o_writer -DDYLD_EXCLAVEKIT_UNAVAILABLE= -DDYLD_DRIVERKIT_UNAVAILABLE= -Ilibdyld -Icache_builder -Iother-tools -DBUILDING_DYLD=1 -I$R/src/include -D_DONT_USE_CTYPE_INLINE_ -DXNU_PLATFORM_MacOSX -D_FORTIFY_SOURCE=0 -fno-exceptions -fno-rtti -fno-unwind-tables -fno-threadsafe-statics -D_LIBCPP_NO_EXCEPTIONS=1 -Os -DSUPPORT_VM_LAYOUT=1 -w -ferror-limit=0"
OBJ=$W/dyld-obj; rm -rf $OBJ; mkdir -p $OBJ/err
SRC="$(ls dyld/*.cpp common/*.cpp mach_o/*.cpp lsl/*.cpp | grep -v -x -e common/SymbolsCache.cpp -e mach_o/LinkerOptimizationHints.cpp)"	# not part of dyld: SymbolsCache (cache tools, sqlite), the linker's optimization hints
# one small script per file's work: the flags are too long for xargs -I
cat > $OBJ/cc1.sh <<CC1
o=\$(echo \${1%.*} | tr / _)
$CXX $FL -c \$1 -o $OBJ/\$o.o 2>$OBJ/err/\$o.txt && rm $OBJ/err/\$o.txt
CC1
echo $SRC | xargs -n 1 -P $(sysctl -n hw.ncpu) sh $OBJ/cc1.sh
total=$(echo $SRC | wc -w); ok=$(ls $OBJ/*.o 2>/dev/null | wc -l); echo "compiled: $((ok)) of $((total))"
# the C and assembly files of dyld, then the link: what is undefined is what the static libraries of Apple's build (libc, libsystem_kernel, platform, pthread, libc++) would give
CFL=$(echo "$FL" | sed -e "s/-std=c++20//" -e "s/-nostdinc++//" -e "s| -isystem $L/include||" -e "s| -isystem $W/llvm-libcxx/libcxxabi/include||" -e "s/-fno-rtti//" -e "s/-fno-threadsafe-statics//")
CC=/usr/local/llvm21/bin/clang
for f in dyld/glue.c dyld/dyldStartup.s lsl/ProtectedStack.s; do o=$OBJ/$(echo ${f%.*} | tr / _).o; $CC $(case $f in *.s) echo "$CFL" | sed "s/-include [^ ]*dyld_prelude.h//";; *) echo "$CFL";; esac) -c $f -o $o 2>$OBJ/err/$(basename $f).txt && rm $OBJ/err/$(basename $f).txt || { echo "== $f"; grep -m5 error: $OBJ/err/$(basename $f).txt; }; done
# the digests (our src/digest.c over FreeBSD's SHA) against the system's tools, built natively before they go into dyld
D=$OBJ/digest; mkdir -p $D
cc -w -I$R/src/include -I$R/src/include/shim -I$R/upstream/freebsd-sha -o $D/t $R/tools/sdk/test-digest.c $R/src/digest.c $R/upstream/freebsd-sha/sha1.c $R/upstream/freebsd-sha/sha256c.c $R/upstream/freebsd-sha/sha512c.c && $D/t $D/data > $D/ours && { sha1 -q $D/data; sha256 -q $D/data; sha384 -q $D/data; } > $D/ref && cmp -s $D/ours $D/ref && echo "digest test: SHA-1, SHA-256, SHA-384 as the system tools" || { echo "digest test FAILED"; exit 1; }
# ours: the stand-ins for what is closed (src/stubs.c, stubs.cpp, digest.c) and FreeBSD's SHA code
for f in $R/src/stubs.c $R/src/digest.c $R/upstream/freebsd-sha/sha1.c $R/upstream/freebsd-sha/sha256c.c $R/upstream/freebsd-sha/sha512c.c; do
  n=$(basename $f .c); $CC $CFL -std=gnu11 -Wno-implicit-function-declaration -I$R/src/include/shim -I$R/upstream/freebsd-sha -I$W/libplatform/private -c $f -o $OBJ/pear_$n.o 2>$OBJ/err/$n.txt && rm $OBJ/err/$n.txt || { echo "== $n"; grep -m5 error: $OBJ/err/$n.txt; }
done
$CXX $FL -c $R/src/stubs.cpp -o $OBJ/pear_stubs_cpp.o 2>$OBJ/err/stubs_cpp.txt && rm $OBJ/err/stubs_cpp.txt || { echo "== stubs.cpp"; grep -m5 error: $OBJ/err/stubs_cpp.txt; }
. "$H/build-dyld-libs.sh"
/usr/local/llvm21/bin/ld64.lld --error-limit=0 -arch x86_64 -platform_version macos 14.0 14.0 -e __dyld_start -pagezero_size 0 -image_base 0 -fixup_chains -exported_symbol __dyld_start -o $W/dyld-obj/dyld.exe $OBJ/*.o $OBJ/lib*.a > $OBJ/link.txt 2>&1 && python3 $R/tools/sdk/mkdylinker.py $OBJ/dyld.exe $OBJ/dyld && echo "LINKED: $OBJ/dyld" || {
  grep "undefined symbol" $OBJ/link.txt | sed -e "s/.*undefined symbol: //" | sort -u > $OBJ/undefined.txt; echo "undefined symbols: $(wc -l < $OBJ/undefined.txt)"; }
cat $OBJ/err/*.txt 2>/dev/null | grep -E "error:" | sed -E 's/^[^ ]+ //' | sort | uniq -c | sort -rn | head -14
[ -f $OBJ/dyld ] || { echo "dyld did not link (see $OBJ/err and $OBJ/link.txt)"; exit 1; }
[ -n "$OUT" ] && cp $OBJ/dyld "$OUT"
exit 0
