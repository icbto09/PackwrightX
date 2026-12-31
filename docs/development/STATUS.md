# Development status

**Phase:** Phase 3 — Files-mediated RecompileX integration.

**Branch:** `ios-development`, based on `f5d7c3bd7254d04638d281331a56ea3998f55080`.

**Latest source commit:** `a9a255efe88a5688e0d2f4a44151d100616c2535` (`Fix iOS 17 SwiftUI accessibility modifier [skip ci]`), based on `669dba47e4941b07ee51b52fdb342d10b63499b1`.

**Readiness:** The user reports successful end-to-end Files-mediated PRAGMATA extraction, RxProbe acceptance, native conversion and IPA packaging, data replacement, and runtime rendering on a physical iPhone. Preserve the source baseline (`a9a255efe88a5688e0d2f4a44151d100616c2535`) and reported generated IPA (410,643,872 bytes); neither the app/source build ID nor IPA is present in this repository. No integration code or build was added in this session.

## Completed

- User reports a successful physical-device metadata parse of a 33.91 GB PRAGMATA FPKG (`PPSA02530`), format v3, with 28 entries.
- User reports successful extraction of that 33.91 GB package in 200 seconds, 17 top-level output items in Files, no recorded diagnostic errors, and successful diagnostic-log export. The derived source-package-equivalent rate is 169.55 MB/s; this is not a direct storage-write measurement.
- User reports the extracted `eboot.bin` and `sce_sys` were accepted by RxProbe; conversion recorded 830 verified cache hits and 10 misses, then native conversion and IPA packaging completed. The generated `Game.dylib` was 1,190,029,160 bytes and IPA 410,643,872 bytes. Replacing existing PRAGMATA game data with the extracted output reproduced startup logos, main menu, and in-game rendering.
- Phase 3 is complete for this reported Files-mediated PRAGMATA workflow. It did not add a PackwrightX-to-RecompileX API or integration code.
- SwiftUI source displays all metadata, inspects PFS paths, selects Files destinations, and exposes progress, speed, ETA, cancellation, capacity preflight, and diagnostic export.
- Extraction reuses `PkgPackage`, stages before publication, streams PFS payloads with a 1 MiB buffer, includes package metadata and empty PFS directories, and safely removes recognized abandoned staging folders.
- Path containment now uses canonical relative paths; progress reads retry changing/invalid responses within the 64 MiB native response limit.
- Existing local launcher, separated fingerprints, artifact management, offline processing, and caches are unchanged.
- User-reported first Phase 2 build reached Swift compilation after NativeAOT and framework packaging succeeded; see `TESTING.md` for the exact error.

## Unverified / blockers

- The exact source revision behind the successful device run is unknown. ABI 3 symbol/link evidence, Swift concurrency diagnostics, ARM64, framework dependencies, and Mach-O minimum for that app build are not recorded.
- User-reported extraction does not establish peak memory, cancellation behavior, interrupted-operation recovery, USB-C/external-provider behavior, or complete parity with desktop extraction. Device model, iOS version, app/build ID, tested source revision, item listing, and exported log contents were not supplied.
- Airplane Mode/offline-isolation behavior was not reported or verified. The reported Files handoff and successful conversion do not prove the full workflow remains network-independent under isolation.
- Progress polling cancels after five minutes without an observable change or at 24 hours. After cancellation/error, the app waits for native termination and retains file scopes; an uninterruptible I/O call could keep that wait alive.
- PFS index/DTO/decoded UI memory scales with entry count; each metadata entry is currently materialized by the existing engine while being written.

## Next steps

1. Preserve the current source and reported local IPA baseline; do not add integration code or rebuild without a separate need and authorization.
2. Test desktop extraction parity, peak memory, cancellation and interrupted-stage recovery, external USB-C storage, and offline isolation separately.
3. Record device/app/build identifiers and diagnostic evidence if available without adding package data, IPA, paths, credentials, or user data to Git.
4. Keep signing and CI deferred.
