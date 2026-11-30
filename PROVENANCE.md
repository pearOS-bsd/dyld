# Provenance - what was taken from other projects

Everything under `upstream/` is unmodified source of other open projects, copied for study and as the starting point of our implementation. Each folder keeps the licence files it came with. Our own code lives outside `upstream/`.

| folder | origin | tag / commit | licence | files |
|---|---|---|---|---|
| `upstream/dyld` | github.com/apple-oss-distributions/dyld | `dyld-1378` / `fd8d0c4` (fetched 2026-11-17; `.git` removed) | Apple Public Source License 2.0 (`APPLE_LICENSE`) | 482 (9752 KB) |
| `upstream/freebsd-sha` | github.com/freebsd/freebsd-src `sys/crypto` (sha1, sha2) | `release/14.3.0` (fetched 2026-12-01) | BSD-2-Clause (Colin Percival, Allan Jude), BSD-3-Clause (sha1: WIDE Project), per file headers | 11 |
