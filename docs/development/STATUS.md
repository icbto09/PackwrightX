# Development status

**Phase:** Phase 2 — package filesystem inspection and streaming extraction.

**Branch:** `ios-development`, based on `f5d7c3bd7254d04638d281331a56ea3998f55080`.

**Latest source commit:** `92dca0fc412608ff6258010e9270d4e69aa746ef` (`Implement PackwrightX Phase 2 extraction [skip ci]`). Phase 2 source and documentation are pushed to `origin/ios-development`.

**Readiness:** Phase 2 implementation is prepared for the user's local launcher build. It has **not been compiled or device-tested**. No build or CI was started. ABI 2 now adds complete PFS metadata inspection and opaque extraction operations using the existing C# engine. The earlier physical-device metadata test passed as reported by the user; it does not validate these new changes.

## Completed

- The user reports that an iPhone opened a 33.91 GB PRAGMATA FPKG (`PPSA02530`), reported format version 3, and returned all 28 metadata entries with filenames, sizes, and encryption flags.
- SwiftUI source now displays all metadata entries, inspects file/directory indexes, selects a destination through Files, and exposes extraction progress, transfer speed, estimated remaining time, cancel, and diagnostic-log export.
- Extraction reuses `PkgPackage.ExtractTo`, streams through a 1 MiB content buffer, checks cancellation during each file transfer, stages output before final publication, and surfaces partial-cleanup failures.
- Destination capacity is checked with a 5%/128 MiB safety margin. Selected source/destination security scopes are held for the operation.
- Diagnostic export uses the existing path-free persistent log.
- Existing launcher, separated build fingerprints, local artifact management, and cache layout are unchanged.

## Unverified / blockers

- Phase 2 NativeAOT and Swift changes are uncompiled. C ABI symbols, ABI 2 linking, concurrency diagnostics, and AOT compatibility remain to be verified by the user's launcher build.
- Files-provider and USB-C destination behavior, extraction throughput, memory use, cancellation cleanup, capacity failures, and log export have not been device-tested.
- The package filesystem index and decoded metadata arrays scale with entry count. Extraction payload buffering is bounded, but total process memory is not constant for packages with very large indexes.
- External provider capacity reporting may be unavailable; the UI currently fails closed in that case.

## Next steps

1. User runs `~/packwrightx-build.sh` from Terminal; inspect its local build log for ABI/AOT/Swift diagnostics.
2. Install that user-built IPA using the user's chosen local sideloading route, then test inspection and extraction to internal and USB-C Files locations.
3. Measure peak memory and throughput; cancel a large file transfer and verify staging cleanup; exercise low-space and provider-capacity-unavailable cases.
4. Record the build identifier, device/iOS version, and test outcomes here and in `TESTING.md`. Never add the package to Git or logs.
5. Keep Apple signing configuration, CI, and RecompileX implementation deferred until separately authorized/planned.
