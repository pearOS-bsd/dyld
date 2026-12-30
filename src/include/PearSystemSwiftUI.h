#ifndef PEAR_SYSTEM_SWIFTUI_H
#define PEAR_SYSTEM_SWIFTUI_H
// SPDX-License-Identifier: BSD-2-Clause
// pearOS (docs/SYSTEM-SWIFTUI.md)

namespace dyld4 {

class SyscallDelegate;

// the framework search directory with our SwiftUI, or nullptr (not installed, or wsbsd_swiftui="mac")
const char* pearSystemSwiftUIDir(const SyscallDelegate& sys);

// the path to load for a dependency of an image outside the shared cache: our SwiftUI where it names SwiftUICore
const char* pearSwiftUILoadPath(const SyscallDelegate& sys, const char* loadPath, const char* clientPath);

} // namespace dyld4

#endif
