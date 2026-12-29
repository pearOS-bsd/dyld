// SPDX-License-Identifier: BSD-2-Clause
#ifndef PEAR_SYSTEM_SWIFTUI_H
#define PEAR_SYSTEM_SWIFTUI_H

namespace mach_o { struct UnsafeHeader; }

namespace dyld4 {

class SyscallDelegate;

// the framework search directory with our SwiftUI for this program, or nullptr when it keeps the shared cache's
const char* pearSystemSwiftUIDir(const mach_o::UnsafeHeader* mainHdr, const SyscallDelegate& sys, bool log);

}

#endif
