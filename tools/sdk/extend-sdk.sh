#!/bin/sh
# SPDX-License-Identifier: BSD-2-Clause
# usage: sh tools/sdk/extend-sdk.sh WORK INCLUDE   adds to INCLUDE (a copy of WORK/sdk/usr/include) the headers that C++ system programs need beyond assemble-sdk.sh:
# private headers of xnu and Libc, sys/syscall.h, the user side Mach headers of libsyscall, stubs for the headers that are not open.
# Used by build-dyld.sh and Security's securityd build.
W="$1"; I="$2"; [ -n "$W" ] && [ -d "$I" ] || { echo "usage: extend-sdk.sh WORK INCLUDE"; exit 1; }
mkdir -p $I/System/sys
cp $W/xnu/bsd/sys/reason.h $I/System/sys/ 2>/dev/null
cp $W/Libc/include/FreeBSD/nl_types.h $I/ 2>/dev/null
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
/* written by extend-sdk.sh: Apple's header is not open; the messages go nowhere */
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
