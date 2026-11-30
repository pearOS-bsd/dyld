/* SPDX-License-Identifier: BSD-2-Clause */
/* The pieces of libc++ and of the linker-only code of mach_o that dyld's objects refer to.  Written for pearOS. */
#include <new>
#include <string>
#include <stdlib.h>
#include "ChainedFixups.h"

void *operator new(std::size_t n) { void *p = malloc(n ? n : 1); if (!p) __builtin_trap(); return p; }
void operator delete(void *p, std::size_t) noexcept { free(p); }

/* what the string and hash members declared "exported from the ABI" (libc++.dylib) would give */
template class std::__1::basic_string<char>;
/* writing fixups is the linker's and cache builder's work, never dyld's */
mach_o::Error mach_o::ChainedFixups::PointerFormat::writeChainEntry(const Fixup &, const void *, uint64_t, std::span<const MappedSegment *>) const
{
	__builtin_trap();
}
