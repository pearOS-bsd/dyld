# Our SwiftUI as the system's

pearOS gives a compiled program our SwiftUI (pearOS-bsd/SwiftUI) without any `DYLD_*` variable.  This is done by pearOS'
dyld only (`/usr/libexec/pearos/dyld`); the Mac's dyld always takes the shared cache's SwiftUI.

## Why dyld

A Mac has SwiftUI in the shared cache, and dyld does not look for a file at a cached path.  pearOS cannot rebuild Apple's
cache.  Putting a file at Apple's path would replace SwiftUI for every program, also for those that import names ours does
not have yet (they would stop with "Symbol not found").

## Rule (`src/PearSystemSwiftUI.cpp`, `src/patches/system-swiftui.patch`)

Ours is `/usr/local/lib/pear-swiftui/SwiftUI.framework`.  dyld adds that directory to the program's framework search paths,
after any `DYLD_FRAMEWORK_PATH`, when all of these hold:

1. the main executable links `/System/Library/Frameworks/SwiftUI.framework/Versions/A/SwiftUI`;
2. ours exports every non-weak name the main executable imports from it;
3. the main executable takes no non-weak name from SwiftUICore (it would get Apple's types next to ours);
4. `/var/run/pear-swiftui.off` does not exist (boot writes it for `wsbsd_swiftui="mac"`).

The effect is that of `DYLD_FRAMEWORK_PATH`: the cache's own clients of SwiftUI in that process get ours too, and files at
cached paths are looked at before the cache.

Limits: only the main executable is examined.  A framework inside the application, or a plug-in loaded with `dlopen`, that
imports a name ours lacks fails to load.  AppKit keeps Apple's SwiftUICore, so the runtime reports classes defined twice.

`DYLD_PRINT_LIBRARIES=1` (or `DYLD_PRINT_SEARCHING=1`) prints which SwiftUI was chosen and, for Apple's, how many names
ours lacks and the first of them.
