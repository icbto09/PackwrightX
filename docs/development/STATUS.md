# Development status

**Phase:** Phase 2 — package filesystem inspection and streaming extraction.

**Branch:** `ios-development`, based on `f5d7c3bd7254d04638d281331a56ea3998f55080`.

**Latest source commit:** `a9a255efe88a5688e0d2f4a44151d100616c2535` (`Fix iOS 17 SwiftUI accessibility modifier [skip ci]`), based on `669dba47e4941b07ee51b52fdb342d10b63499b1`.

**Readiness:** Preserve the Phase 2 implementation as the stable source baseline (`a9a255efe88a5688e0d2f4a44151d100616c2535`). The user reports successful physical-device extraction and diagnostic export. The tested app/build identity was not supplied, so this result cannot be tied to an exact source commit. Phase 2 is not fully validated: peak memory, cancellation/recovery, external USB-C storage, and extraction parity remain open. Phase 3 is planning-only and awaits review; no build or CI was started in this session.

## Completed

- User reports a successful physical-device metadata parse of a 33.91 GB PRAGMATA FPKG (`PPSA02530`), format v3, with 28 entries.
- User reports successful extraction of that 33.91 GB package in 200 seconds, 17 top-level output items in Files, no recorded diagnostic errors, and successful diagnostic-log export. The derived source-package-equivalent rate is 169.55 MB/s; this is not a direct storage-write measurement.
- SwiftUI source displays all metadata, inspects PFS paths, selects Files destinations, and exposes progress, speed, ETA, cancellation, capacity preflight, and diagnostic export.
- Extraction reuses `PkgPackage`, stages before publication, streams PFS payloads with a 1 MiB buffer, includes package metadata and empty PFS directories, and safely removes recognized abandoned staging folders.
- Path containment now uses canonical relative paths; progress reads retry changing/invalid responses within the 64 MiB native response limit.
- Existing local launcher, separated fingerprints, artifact management, offline processing, and caches are unchanged.
- User-reported first Phase 2 build reached Swift compilation after NativeAOT and framework packaging succeeded; see `TESTING.md` for the exact error.

## Unverified / blockers

- The exact source revision behind the successful device run is unknown. ABI 3 symbol/link evidence, Swift concurrency diagnostics, ARM64, framework dependencies, and Mach-O minimum for that app build are not recorded.
- User-reported extraction does not establish peak memory, cancellation behavior, interrupted-operation recovery, USB-C/external-provider behavior, or complete parity with desktop extraction. Device model, iOS version, app/build ID, tested source revision, item listing, and exported log contents were not supplied.
- Progress polling cancels after five minutes without an observable change or at 24 hours. After cancellation/error, the app waits for native termination and retains file scopes; an uninterruptible I/O call could keep that wait alive.
- PFS index/DTO/decoded UI memory scales with entry count; each metadata entry is currently materialized by the existing engine while being written.

## Next steps

1. Keep the current Phase 2 source unchanged while documenting the user-reported extraction result; obtain exact device/app/build identifiers in a later test record if available.
2. Complete the outstanding memory, cancellation, interrupted-stage recovery, external USB-C, capacity, and desktop-parity checks before declaring Phase 2 complete.
3. Review the Phase 3 RecompileX handoff plan and decide its supported local integration boundary before any implementation or build.
4. Keep signing, CI, and RecompileX implementation deferred; do not commit packages, paths, credentials, or user data.
