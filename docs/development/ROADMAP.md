# Roadmap

## Phase 1 — native foundation and metadata

### Complete

- Establish `ios-development` from baseline `f5d7c3bd7254d04638d281331a56ea3998f55080`; preserve GPL licensing, upstream attribution and existing desktop C# projects.
- Add SwiftUI, .NET 10 NativeAOT ARM64 framework and versioned C ABI; build and link ABI 1 without unresolved AOT diagnostics; verify prior unsigned IPA architecture, system dependencies, and actual app Mach-O iOS 17.0 minimum.
- Establish persistent docs, path-free diagnostics and a resumable single-script build flow with separate backend/framework/frontend fingerprints.
- Install the local launcher and relocate the Mac mini checkout to `~/Developer/PackwrightX`; retain local history and build caches.
- User reports successful physical-device package metadata parsing: a 33.91 GB PRAGMATA FPKG (`PPSA02530`), format v3 and 28 entries with filenames, sizes and encryption flags. Device/build details are not supplied. This verifies the metadata feature, not Phase 2.

### Still tracked

- ABI 3 NativeAOT compilation and framework packaging are user-reported as passed at commit `669dba47e4941b07ee51b52fdb342d10b63499b1`; the SwiftUI compile failed. The current modifier correction is uncompiled. Phase 1's completed app evidence remains historical ABI 1 evidence.
- Record device model, iOS version, app/build ID and diagnostic evidence when available; do not store user package data.
- Decide whether to wire the header-only retail FIH fallback through a small AOT-safe seam.

## Phase 2 — PFS inspection and extraction

### Source implementation prepared (ABI 3; backend compiled per user report, frontend correction pending)

- Expose full PFS inspection, opaque extraction lifecycle calls, bounded JSON serialization, and a native terminal wait through ABI 3.
- Reuse `PkgPackage.Files`, `.Directories`, `OpenFile`, and `ExtractTo`; do not add a second parser/extractor.
- Include the desktop engine's metadata mode and all empty PFS directories. Publish a root-level title folder with metadata under `sce_sys`.
- Use 1 MiB streamed payload transfer, cancellation checks during long-file reads, per-destination locking, staging, canonical path containment, and surfaced cleanup errors.
- Bound progress polling with a no-progress and total-duration watchdog. Keep security-scoped URLs and coordinated folder access until the worker reports terminal.
- Provide Files file/folder selection, a package-named output folder, capacity preflight with a 5% or 128 MiB reserve, progress, smoothed speed, ETA, cancellation, and diagnostic log export.
- Display all package metadata entries and all indexed PFS files/directories. Cap JSON serialization at 64 MiB and retry transient capacity/decode failures a finite number of times; document index and decoded entry memory scaling.
- Keep the local launcher and build fingerprints unchanged; no source package or output artifacts enter Git.
- User-reported build at `669dba47e4941b07ee51b52fdb342d10b63499b1`: NativeAOT and framework packaging passed; SwiftUI compilation failed because `Text.accessibilityLiveRegion` is unavailable. The modifier was removed. This correction is uncompiled.

### Remaining implementation validation / completion criteria

1. User reruns `~/packwrightx-build.sh`; confirm SwiftUI compiles and matching NativeAOT/framework stages resume from cache. Resolve any remaining visible AOT/Swift/concurrency errors without suppression; verify ABI 3 symbols, ARM64, dependencies, and actual app Mach-O minimum.
2. Test import and PFS inspection on device, including a package with a large file index; measure memory and ensure the response limit is clear and actionable.
3. Extract to internal Files and an attached USB-C Files destination; verify content and folder publication, throughput, progress/ETA and provider capacity behavior.
4. Cancel during a large file and confirm terminal wait, retention of security scopes through worker termination, and removal of staging. Exercise insufficient space, unknown provider capacity, write failure, preexisting output folder and cleanup failure where practical.
5. Export diagnostics through Files and inspect that no local path, package content or exception text is present.
6. Record exact build/device IDs, diagnostic evidence, memory measurements, failures and regressions in `TESTING.md` and related docs.

The phase is **not build-ready as a verified app binary**. Backend compilation and framework packaging are user-reported successes; the current frontend correction is source-ready for the next local incremental build. External storage, runtime extraction, cancellation, cleanup/recovery and memory remain unverified. A native I/O call that never returns can keep the post-cancellation terminal wait active so document access is not released early.

## Phase 3 — RecompileX adapter

- Define a stable capability/operation contract before implementation.
- Keep a separate RecompileX adapter; do not couple SwiftUI to engine internals.
- Preserve local-only processing and avoid adding network requirements.
- Completion requires independently verified backend behavior, error/progress/cancellation support and device tests.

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
