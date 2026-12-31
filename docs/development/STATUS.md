# Development status

**Phase:** Phase 2 — package filesystem inspection and streaming extraction.

**Branch:** `ios-development`, based on `f5d7c3bd7254d04638d281331a56ea3998f55080`.

**Latest source commit:** `085a69f5cac8761d1176142b96f0b6ac52a3d67d` (`Harden PackwrightX Phase 2 extraction [skip ci]`), based on `5f79f3de31c7fe7018c318222722f2cc64df47ea`. The changelog records the exact source commit.

**Readiness:** Ready for the user's next local build after the source and docs commit. Current changes have not been compiled, built, or device-tested. No build or CI was started. Phase 2 now targets ABI 3, bounded/retried JSON reads, native terminal waiting, desktop-equivalent metadata and empty-directory extraction, and stricter destination containment.

## Completed

- User reports a successful physical-device metadata parse of a 33.91 GB PRAGMATA FPKG (`PPSA02530`), format v3, with 28 entries.
- SwiftUI source displays all metadata, inspects PFS paths, selects Files destinations, and exposes progress, speed, ETA, cancellation, capacity preflight, and diagnostic export.
- Extraction reuses `PkgPackage`, stages before publication, streams PFS payloads with a 1 MiB buffer, includes package metadata and empty PFS directories, and safely removes recognized abandoned staging folders.
- Path containment now uses canonical relative paths; progress reads retry changing/invalid responses within the 64 MiB native response limit.
- Existing local launcher, separated fingerprints, artifact management, offline processing, and caches are unchanged.

## Unverified / blockers

- ABI 3 NativeAOT and Swift source is uncompiled. Exports, framework linking, Swift concurrency diagnostics, ARM64, dependencies, and Mach-O minimum version need the user's local build.
- Files providers, USB-C media, extraction, memory, cancellation cleanup, log export, and recovery have not been tested on device.
- Progress polling cancels after five minutes without an observable change or at 24 hours. After cancellation/error, the app waits for native termination and retains file scopes; an uninterruptible I/O call could keep that wait alive.
- PFS index/DTO/decoded UI memory scales with entry count; each metadata entry is currently materialized by the existing engine while being written.

## Next steps

1. User runs `~/packwrightx-build.sh`; review visible diagnostics and verify ABI 3 symbols, ARM64, framework dependencies, and app Mach-O minimum.
2. Device-test extraction to internal and USB-C Files locations, including RecompileX folder layout, empty directories, progress, cancellation, interrupted-stage recovery, capacity failures, and diagnostic export.
3. Measure memory and throughput and record exact build/device identifiers and results in `TESTING.md`.
4. Keep signing, CI, and RecompileX implementation deferred; do not commit packages, paths, credentials, or user data.
