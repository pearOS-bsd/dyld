// SPDX-License-Identifier: BSD-2-Clause
// pearOS: our SwiftUI (github.com/pearOS-bsd/SwiftUI) is the system's, without any DYLD_* variable (docs/SYSTEM-SWIFTUI.md).
// A Mac has SwiftUI in the shared cache and pearOS cannot rebuild Apple's cache, so ours is a file in a directory of its own, and
// dyld adds that directory to the framework search paths of every program, exactly as DYLD_FRAMEWORK_PATH would (the cache's copy is
// then overridden, for the cache's own clients of SwiftUI too).  Ours holds SwiftUICore's names as well, so a dependency on
// SwiftUICore of an image outside the cache is given ours.  There is no choice per program: a name ours lacks is a missing symbol.

#include <string.h>

#include "DyldDelegates.h"

#include "PearSystemSwiftUI.h"

#define PEAR_SWIFTUI_DIR  "/usr/local/lib/pear-swiftui"
#define PEAR_SWIFTUI_OURS PEAR_SWIFTUI_DIR "/SwiftUI.framework/Versions/A/SwiftUI"
#define PEAR_SWIFTUI_OFF  "/var/run/pear-swiftui.off"	// written at boot by pearos.conf wsbsd_swiftui="mac"

#define APPLE_SWIFTUI     "/System/Library/Frameworks/SwiftUI.framework/Versions/A/SwiftUI"
#define APPLE_SWIFTUICORE "/System/Library/Frameworks/SwiftUICore.framework/Versions/A/SwiftUICore"

namespace dyld4 {

static bool pearOursInUse(const SyscallDelegate& sys)
{
    return !sys.fileExists(PEAR_SWIFTUI_OFF) && sys.fileExists(PEAR_SWIFTUI_OURS);
}

const char* pearSystemSwiftUIDir(const SyscallDelegate& sys)
{
    return pearOursInUse(sys) ? PEAR_SWIFTUI_DIR : nullptr;
}

const char* pearSwiftUILoadPath(const SyscallDelegate& sys, const char* loadPath, const char* clientPath)
{
    if ( strcmp(loadPath, APPLE_SWIFTUICORE) != 0 )
        return loadPath;
    // what we ship beside ours links Apple's core on purpose (libPearAppleGlue: the class Apple's core asks SwiftUI for)
    if ( strncmp(clientPath, PEAR_SWIFTUI_DIR "/", sizeof(PEAR_SWIFTUI_DIR)) == 0 )
        return loadPath;
    return pearOursInUse(sys) ? APPLE_SWIFTUI : loadPath;
}

} // namespace dyld4
