// SPDX-License-Identifier: BSD-2-Clause
// pearOS: our SwiftUI (github.com/pearOS-bsd/SwiftUI) as the system's, without any DYLD_* variable (docs/SYSTEM-SWIFTUI.md).
// A Mac has SwiftUI in the shared cache and pearOS cannot rebuild Apple's cache, so ours is a file in a directory of its own, and
// dyld adds that directory to the framework search paths of a program, exactly as DYLD_FRAMEWORK_PATH would (the cache's copy is
// then overridden, for the cache's own clients of SwiftUI too).  It does so only when ours defines every name the program imports
// from SwiftUI: a program ours cannot serve keeps Apple's and starts as before.

#include <fcntl.h>
#include <string.h>
#include <unistd.h>

#include "Defines.h"
#include "DyldDelegates.h"
#include "DyldProcessConfig.h"
#include "ExportsTrie.h"
#include "Image.h"
#include "Symbol.h"
#include "UnsafeHeader.h"

#include "PearSystemSwiftUI.h"

#define PEAR_SWIFTUI_DIR  "/usr/local/lib/pear-swiftui"
#define PEAR_SWIFTUI_OURS PEAR_SWIFTUI_DIR "/SwiftUI.framework/Versions/A/SwiftUI"
#define PEAR_SWIFTUI_OFF  "/var/run/pear-swiftui.off"	// written at boot by pearos.conf wsbsd_swiftui="mac"

#define APPLE_SWIFTUI     "/System/Library/Frameworks/SwiftUI.framework/Versions/A/SwiftUI"
#define APPLE_SWIFTUICORE "/System/Library/Frameworks/SwiftUICore.framework/Versions/A/SwiftUICore"

namespace dyld4 {

const char* pearSystemSwiftUIDir(const mach_o::UnsafeHeader* mainHdr, const SyscallDelegate& sys, bool log)
{
    // the program's own direct imports decide: no SwiftUI among its dylibs, nothing to do
    struct Deps { bool ui[256]; bool core[256]; bool any; int ordinal; };
    __block Deps deps = {};
    mainHdr->forEachLinkedDylib(^(const char* loadPath, mach_o::LinkedDylibAttributes, mach_o::Version32, mach_o::Version32, bool, bool& stop) {
        int ordinal = ++deps.ordinal;
        if ( ordinal >= 256 )
            return;
        if ( strcmp(loadPath, APPLE_SWIFTUI) == 0 )
            deps.ui[ordinal] = deps.any = true;
        else if ( strcmp(loadPath, APPLE_SWIFTUICORE) == 0 )
            deps.core[ordinal] = true;
    });
    if ( !deps.any || sys.fileExists(PEAR_SWIFTUI_OFF) || !sys.fileExists(PEAR_SWIFTUI_OURS) )
        return nullptr;

    Diagnostics diag;
    int         fd   = -1;
    size_t      size = 0;
    const void* file = sys.mapFileReadOnly(diag, PEAR_SWIFTUI_OURS, &fd, &size);
    if ( file == nullptr )
        return nullptr;

    __block unsigned    missing = 0;
    __block const char* first   = nullptr;
    if ( (size > sizeof(mach_header_64)) && (((const mach_header*)file)->magic == MH_MAGIC_64) ) {
        mach_o::Image ours(file, size, mach_o::Image::MappingKind::wholeSliceMapped);
        mach_o::Image main((const mach_header*)mainHdr);
        const mach_o::Image* oursPtr = &ours;
        if ( ours.hasExportsTrie() ) {
            main.forEachBindTarget(^(const mach_o::Fixup::BindTarget& target, bool& stop) {
                if ( (target.libOrdinal <= 0) || (target.libOrdinal >= 256) || target.weakImport )
                    return;
                bool fails = false;
                if ( deps.ui[target.libOrdinal] ) {
                    mach_o::Symbol symbol;
                    fails = !oursPtr->exportsTrie().hasExportedSymbol(target.symbolName.c_str(), symbol);
                }
                // a name taken from Apple's SwiftUICore would give the program Apple's types next to ours
                else if ( deps.core[target.libOrdinal] ) {
                    fails = true;
                }
                if ( fails && (missing++ == 0) )
                    first = target.symbolName.c_str();
            });
        }
        else {
            missing = 1;
        }
    }
    else {
        missing = 1;
    }
    if ( log ) {
        if ( missing == 0 )
            console("pearOS: SwiftUI from " PEAR_SWIFTUI_DIR "\n");
        else
            console("pearOS: Apple's SwiftUI, ours lacks %u imported names, first %s\n", missing, first ? first : "(none)");
    }
    sys.unmapFile(file, size);
    sys.close(fd);
    return (missing == 0) ? PEAR_SWIFTUI_DIR : nullptr;
}

} // namespace dyld4
