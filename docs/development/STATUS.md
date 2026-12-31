# Development status

**Phase:** Phase 2 — package filesystem inspection and streaming extraction.

**Branch:** `ios-development`, based on `f5d7c3bd7254d04638d281331a56ea3998f55080`.

**Latest source commit:** `a9a255efe88a5688e0d2f4a44151d100616c2535` (`Fix iOS 17 SwiftUI accessibility modifier [skip ci]`), based on `669dba47e4941b07ee51b52fdb342d10b63499b1`.

**Readiness:** Ready for the user's next local incremental build. The user reports NativeAOT compilation and framework packaging succeeded at `669dba47e4941b07ee51b52fdb342d10b63499b1`, then SwiftUI compilation failed on an unsupported accessibility modifier. The modifier has been removed in source; this correction is uncompiled. No build or CI was started in this session.

## Completed

- User reports a successful physical-device metadata parse of a 33.91 GB PRAGMATA FPKG (`PPSA02530`), format v3, with 28 entries.
- SwiftUI source displays all metadata, inspects PFS paths, selects Files destinations, and exposes progress, speed, ETA, cancellation, capacity preflight, and diagnostic export.
- Extraction reuses `PkgPackage`, stages before publication, streams PFS payloads with a 1 MiB buffer, includes package metadata and empty PFS directories, and safely removes recognized abandoned staging folders.
- Path containment now uses canonical relative paths; progress reads retry changing/invalid responses within the 64 MiB native response limit.
- Existing local launcher, separated fingerprints, artifact management, offline processing, and caches are unchanged.
- User-reported first Phase 2 build reached Swift compilation after NativeAOT and framework packaging succeeded; see `TESTING.md` for the exact error.

## Unverified / blockers

- The latest Swift source correction has not been compiled. ABI 3 symbol/link evidence, Swift concurrency diagnostics, ARM64, framework dependencies, and Mach-O minimum need to be checked on the successful next local build; earlier backend/framework success does not cover this correction.
- Files providers, USB-C media, extraction, memory, cancellation cleanup, log export, and recovery have not been tested on device.
- Progress polling cancels after five minutes without an observable change or at 24 hours. After cancellation/error, the app waits for native termination and retains file scopes; an uninterruptible I/O call could keep that wait alive.
- PFS index/DTO/decoded UI memory scales with entry count; each metadata entry is currently materialized by the existing engine while being written.

## Next steps

1. User reruns `~/packwrightx-build.sh`; verify the frontend correction and confirm the cached NativeAOT/framework stages resume without recompilation when their fingerprints match.
2. Device-test extraction to internal and USB-C Files locations, including RecompileX folder layout, empty directories, progress, cancellation, interrupted-stage recovery, capacity failures, and diagnostic export.
3. Measure memory and throughput and record exact build/device identifiers and results in `TESTING.md`.
4. Keep signing, CI, and RecompileX implementation deferred; do not commit packages, paths, credentials, or user data.
