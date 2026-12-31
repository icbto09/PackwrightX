# Roadmap

## Phase 1 — native foundation and metadata

### Complete

- Establish `ios-development` from baseline `f5d7c3bd7254d04638d281331a56ea3998f55080`; preserve GPL licensing, upstream attribution and existing desktop C# projects.
- Add SwiftUI, .NET 10 NativeAOT ARM64 framework and versioned C ABI; build and link ABI 1 without unresolved AOT diagnostics; verify prior unsigned IPA architecture, system dependencies, and actual app Mach-O iOS 17.0 minimum.
- Establish persistent docs, path-free diagnostics and a resumable single-script build flow with separate backend/framework/frontend fingerprints.
- Install the local launcher and relocate the Mac mini checkout to `~/Developer/PackwrightX`; retain local history and build caches.
- User reports successful physical-device package metadata parsing: a 33.91 GB PRAGMATA FPKG (`PPSA02530`), format v3 and 28 entries with filenames, sizes and encryption flags. Device/build details are not supplied. This verifies the metadata feature, not Phase 2.

### Still tracked

- ABI 3 NativeAOT compilation and framework packaging are user-reported as passed at commit `669dba47e4941b07ee51b52fdb342d10b63499b1`; that attempt's SwiftUI compile failed. The modifier was removed in source, and a later device extraction report indicates a working app was used, but the tested binary identity is unknown. Phase 1's earlier completed app evidence remains historical ABI 1 evidence.
- Record device model, iOS version, app/build ID and diagnostic evidence when available; do not store user package data.
- Decide whether to wire the header-only retail FIH fallback through a small AOT-safe seam.

## Phase 2 — PFS inspection and extraction

### Stable source baseline with one successful user-reported device run

- Expose full PFS inspection, opaque extraction lifecycle calls, bounded JSON serialization, and a native terminal wait through ABI 3.
- Reuse `PkgPackage.Files`, `.Directories`, `OpenFile`, and `ExtractTo`; do not add a second parser/extractor.
- Include the desktop engine's metadata mode and all empty PFS directories. Publish a root-level title folder with metadata under `sce_sys`.
- Use 1 MiB streamed payload transfer, cancellation checks during long-file reads, per-destination locking, staging, canonical path containment, and surfaced cleanup errors.
- Bound progress polling with a no-progress and total-duration watchdog. Keep security-scoped URLs and coordinated folder access until the worker reports terminal.
- Provide Files file/folder selection, a package-named output folder, capacity preflight with a 5% or 128 MiB reserve, progress, smoothed speed, ETA, cancellation, and diagnostic log export.
- Display all package metadata entries and all indexed PFS files/directories. Cap JSON serialization at 64 MiB and retry transient capacity/decode failures a finite number of times; document index and decoded entry memory scaling.
- Keep the local launcher and build fingerprints unchanged; no source package or output artifacts enter Git.
- User reports extracting a 33.91 GB PRAGMATA FPKG on a physical device in 200 seconds (169.55 MB/s derived source-package-equivalent rate), creating 17 top-level items in Files, recording no diagnostic errors, and exporting the diagnostic log successfully. Tested device/app/build/source identifiers were not provided.
- The first recorded ABI 3 build at `669dba47e4941b07ee51b52fdb342d10b63499b1` passed NativeAOT and framework packaging but failed SwiftUI compilation at `Text.accessibilityLiveRegion`. The modifier was removed in `a9a255efe88a5688e0d2f4a44151d100616c2535`; the user-reported extraction shows a working app was later used, but does not identify that binary's source revision.

### Remaining implementation validation / completion criteria

1. Identify the tested app/build/source revision if available; retain the current Phase 2 source baseline unchanged until a reviewed change is requested.
2. Measure peak memory and test cancellation during a large file, native terminal wait, cleanup, and recovery after interruption.
3. Test internal and USB-C/external Files destinations, low/unknown capacity, write failure, and existing output-folder behavior.
4. Compare all extracted files and directories with desktop-engine output, including metadata, empty directories, and required title files. RxProbe acceptance of this PRAGMATA folder is user-reported, but does not establish item-for-item parity across packages; inspect the exported diagnostic log for privacy.
5. Record exact build/device IDs, diagnostics, memory measurements, failures, and regressions in `TESTING.md` and related docs.

Phase 2 has a successful user-reported physical-device extraction, but it is **not fully validated**. The tested binary identity is unknown; memory, cancellation/recovery, external storage, exact parity, and log-content inspection remain open. A native I/O call that never returns can keep the post-cancellation terminal wait active so document access is not released early.

## Phase 3 — RecompileX integration

- **Complete for the reported PRAGMATA path:** the user reports PackwrightX extracted the package on a physical iPhone, RxProbe accepted `eboot.bin` and `sce_sys`, RecompileX completed native conversion and IPA packaging, the output replaced existing PRAGMATA game data, and startup logos, main menu, and in-game rendering were reproduced.
- Reported compiler-cache result: 830 verified hits and 10 misses. Reported outputs: `Game.dylib` 1,190,029,160 bytes; IPA 410,643,872 bytes. Exact artifact hashes, device/OS, and tested source/build identifiers were not supplied.
- The verified handoff is Files-mediated. No direct PackwrightX/RecompileX API, shared container, dependency, launch hook, or integration code was added.
- This milestone does not verify broad package compatibility, extraction parity, memory bounds, cancellation/recovery, external USB-C storage, or offline isolation. Airplane Mode behavior was not reported.
- Preserve the existing source and local IPA baseline; do not add integration code or initiate another build without a separate need and authorization.

## Phase 4 — release readiness

- Review GPLv3 source and installation-information obligations for the selected distribution path.
- Document authorized signing/sideloading steps without committing credentials or profiles.
- Complete device regressions for supported formats, storage, failure cleanup, memory and diagnostics.
- Do not describe an unsigned IPA as installable; require a re-signer before installation.

## Constraints

- No build or CI without user authorization. The user currently intends to run builds with the local launcher; do not start it from Codex.
- No Apple signing configuration unless separately authorized.
- Never commit game files, credentials, signing keys, provisioning profiles, user data or sensitive diagnostic output.
- Keep the existing resumable single script and artifact caches; do not invalidate NativeAOT for Swift-only changes.
