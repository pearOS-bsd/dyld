#!/usr/bin/env python3
# SPDX-License-Identifier: BSD-2-Clause
# usage: versionmap-extend.py VersionMap.h extra.txt -- appends the rows of extra.txt to the table of dyld's generated VersionMap.h (before its closing "}};"),
# skipping a set the table already has.  Row format of extra.txt: SET MACOS_VERSION, hex, one per line ('#' comments).
import re, sys
path, extra = sys.argv[1], sys.argv[2]
src = open(path).read()
have = set(int(m, 16) for m in re.findall(r"\.set = (0x[0-9a-fA-F]+)", src))
rows = []
for line in open(extra):
    line = line.split('#')[0].split()
    if len(line) != 2: continue
    st, mac = int(line[0], 16), int(line[1], 16)
    if st in have: continue
    # the other platforms carry the same release number as the macOS one where Apple aligned them in 2025 (26), else the matching year's number: only macOS is read by pearOS
    ios = mac if mac >= 0x001a0000 else mac + 0x00030000
    rows.append("\t{ .set = 0x%09x, .bridgeos = 0x%08x, .driverkit = 0x%08x, .ios = 0x%08x, .macos = 0x%08x, .tvos = 0x%08x, .watchos = 0x%08x }" % (st, 0x00080300, 0x00170300, ios, mac, ios, 0x000a0300))
if not rows: sys.exit(0)
m = re.search(r'std::array<VersionSetEntry, (\d+)>', src)
src = src.replace(m.group(0), 'std::array<VersionSetEntry, %d>' % (int(m.group(1)) + len(rows)), 1)
i = src.rindex('}};')
body = src[:i].rstrip()
if not body.endswith(','): body += ','
open(path, 'w').write(body + '\n' + ',\n'.join(rows) + '\n' + src[i:])
print("VersionMap.h: %d rows added" % len(rows))
