# Our SwiftUI is the system's

Owner's decision 2026-12-30: pearOS does not keep Apple's SwiftUI.  A compiled program gets ours (pearOS-bsd/SwiftUI) without
any `DYLD_*` variable.  This is done by pearOS' dyld only (`/usr/libexec/pearos/dyld`); the Mac's dyld always takes the shared
cache's.

## Why dyld

A Mac has SwiftUI in the shared cache, and dyld does not look for a file at a cached path.  pearOS cannot rebuild Apple's
cache.

## Rule (`src/PearSystemSwiftUI.cpp`, `src/patches/system-swiftui.patch`)

Ours is `/usr/local/lib/pear-swiftui/SwiftUI.framework`.  Unless `/var/run/pear-swiftui.off` exists (boot writes it for
`wsbsd_swiftui="mac"`, to compare):

1. dyld adds that directory to the framework search paths of every program, after any `DYLD_FRAMEWORK_PATH`.  The cache's
   SwiftUI is overridden, also for the cache's own frameworks that use it.
2. An image outside the shared cache (the program, its embedded frameworks, plug-ins) that links SwiftUICore is given ours,
   which holds SwiftUICore's names too.  `libPearAppleGlue.dylib` is the exception: it binds to Apple's core on purpose.

There is no choice per program any more: a name ours lacks is "Symbol not found" (the program's own imports) or a
`0xBAD4007` slot (a cache framework's use), found with `DYLD_PRINT_LIBRARIES=1` and the crash address.

## What still uses Apple's SwiftUICore

The shared cache's frameworks keep Apple's SwiftUICore.  AppKit and DesignLibrary run their controls on it, so it is loaded
in every AppKit process.  Replacing it for the cache was tried (ours' binary re-exported under SwiftUICore's path): every
AppKit program dies in `+[NSApplication sharedApplication]`, `NSSolariumEnabled`, on a `0xBAD4007` slot.

* AppKit uses 720 names of SwiftUICore/SwiftUI and ours lacks 247; DesignLibrary uses 977 and lacks 306 (518 together,
  release `swiftui-framework` of 2026-12-29, cache of macOS 26.7.2 x86_64).  Many are internals of the view graph
  (`ViewGraphHost`, `_GraphInputs`, `CoreViewRepresentable`, glass).
* A split by client framework is not possible: 666 of the 1713 SwiftUICore GOT slots AppKit and DesignLibrary use are
  shared, cache-wide, with frameworks that use SwiftUI (`forEachPatchableGOTUseOfExport`).

So a cache framework that makes SwiftUI views of its own (JetUI in the App Store, and others) still gets Apple's
SwiftUICore types next to our hosting classes, until ours has AppKit's 518 names and can replace the cache's core.
