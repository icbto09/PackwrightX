# PackwrightX development handoff

## Project and current state

Repository: `https://github.com/icbto09/PackwrightX`

Upstream: `https://github.com/itsmemac/Packwright`

Branch: `ios-development`

Baseline: `f5d7c3bd7254d04638d281331a56ea3998f55080`
Working source base before this Phase 2 change: `e8baba77d2fed4d96fba9039feb346aa20ed371a`. Phase 2 source commit: `92dca0fc412608ff6258010e9270d4e69aa746ef` (`Implement PackwrightX Phase 2 extraction [skip ci]`).

PackwrightX adds native SwiftUI iOS UI while reusing upstream C# processing engines through .NET 10 NativeAOT and a versioned C ABI. The target is a standalone ARM64, no-JIT IPA with local-only processing. Preserve desktop behavior, GPL-3.0 and attribution. Future RecompileX integration is a separate adapter. Never commit/upload game packages, credentials, signing profiles, or sensitive diagnostics. Commits include `[skip ci]`.

**Current readiness:** user-reported Phase 1 physical-device metadata test passed (details below). Phase 2 implementation is in source but has not been compiled, packaged, or runtime-tested. No build or CI was initiated. The user will run `~/packwrightx-build.sh` on the Mac mini.

## User-reported device result

The user reports a physical device opened a 33.91 GB PRAGMATA FPKG (`PPSA02530`), identified format v3, and returned 28 metadata entries including filenames, sizes and encryption flags. Device model, iOS version, app build identifier/hash and diagnostic export were not given. Treat this as user-reported ABI 1 metadata evidence; it does not validate the Phase 2 ABI 2 implementation.

## Phase 2 source changes

- `native/PackwrightX.NativeAOT/Exports.cs`: ABI version 2, PFS filesystem JSON inspection, opaque extraction operation start/progress/cancel/release, bounded JSON response serialization, generated JSON DTOs, status/error envelopes.
- `ios/NativeABI/PackwrightXNative.h`: ABI 2 declarations for inspection/extraction.
- `ios/PackwrightX/BackendClient.swift`: Sendable response models and C ABI calls.
- `ios/PackwrightX/ContentView.swift`: no 12-entry cap; full metadata display, PFS file/directory list, Files package/folder pickers, capacity preflight, extraction progress/speed/ETA/cancel, accessible log export.
- `ios/PackwrightX/DiagnosticLog.swift`: exports the existing path-free persistent log.
- `src/Packwright.Pkg/Reader/PkgPackage.cs`: cancellation checks before/after 1 MiB reads; staging cleanup errors are surfaced in an `AggregateException` rather than silently swallowed.
- Development docs record the implementation and all unverified parts. `scripts/build-ios-ipa.sh`, `scripts/packwrightx-build.sh`, launcher installation and artifacts were not changed.

The app reuses `PkgPackage.Files`, `.Directories`, `OpenFile`, and `ExtractTo`. Extraction uses the existing PFS reader, streams content through a 1 MiB array plus stream buffers, stages beside the final target, validates file lengths, and moves staging only on success. On cancellation/failure it tries to remove the staging directory; a cleanup failure is exposed. Output child directories must not exist already. The UI currently extracts indexed PFS files and does not request optional `includeMetadata` entries.

The package and destination URLs' security scopes are held through their operations. `NSFileCoordinator` wraps package reads and holds the selected destination folder's coordinated write for the full extraction. Files folder selection can target a location surfaced by iOS Files, including attached USB-C media when exposed by Files. Capacity preflight checks available capacity and reserves `max(5%, 128 MiB)`; unavailable capacity fails closed. This support is source implementation only. File-provider write behavior, USB-C, and capacity accuracy need device validation.

Extraction payload buffering is bounded, but total process memory is not constant: the existing PFS index scales with entry count, the bridge projects DTOs, and Swift decodes the complete file/directory list. JSON serialization is capped at 64 MiB and copied directly into the C output buffer; Swift response bytes/Data and decoded objects add further transient memory. Oversized responses fail explicitly. No index paging or large-index measurement exists.

## Architecture and source audit

- NativeAOT project directly references `src/Packwright.Pkg`; no desktop app/Core/Containers/UFS2 dependency is added.
- The C ABI uses fixed-width arguments and caller-owned UTF-8 JSON buffers; no managed objects cross into Swift.
- `Packwright.Pkg` has no explicit NuGet dependency. `Packwright.Core` uses BCnEncoder/SkiaSharp and contains network/console transfer services; Containers uses ZstdSharp; UFS2 includes Windows-only raw-device `kernel32.dll` P/Invoke. These are not in the iOS path.
- Retail header-only FIH fallback is not connected. Do not fabricate support or hide parser/AOT errors.
- App diagnostics persist operation labels/error types only; selected URLs, package contents and exception messages must never be logged. UI may display detailed errors.
- A future RecompileX adapter should be isolated behind a capability/operation contract. No RecompileX code or networking dependency exists.

See `ARCHITECTURE.md` and `FINDINGS.md` for full dependency, memory and failure analysis.

## Previously verified Mac toolchain and Phase 1 build

Last toolchain check (2026-12-30): .NET SDK 10.0.405 at `/Users/nickolaswoodfy/.dotnet`, ARM64 host; Xcode 27.3 build 27C47, iOS SDK 27.3, Swift 6.4.4. Prior ABI 1 NativeAOT-only publish had no AOT warnings/errors. Prior ABI 1 unsigned SwiftUI/Xcode build linked the framework and both exports; app Mach-O minimum was iOS 17.0, framework Mach-O minimum 12.2, binaries ARM64, dependencies Apple system-only/no CoreCLR. Unsigned IPA packaged and resumable stage skips were verified. One visible informational AppIntents metadata warning remained. These facts are historical for ABI 1 and must be rechecked after Phase 2 source changes.

The unsigned IPA must be re-signed by the user's selected sideloading tool before iOS installation. Do not configure Apple signing or run a signed workflow without explicit authorization.

## Launcher and caches

The Mac mini has `~/packwrightx-build.sh` symlinked to the tracked launcher in `~/Developer/PackwrightX`, outside the protected Codex workspace. Command: `~/packwrightx-build.sh`. It fetches/fast-forwards a clean branch, then invokes the existing `scripts/build-ios-ipa.sh --unsigned-ipa`. It maintains separate backend, framework and frontend fingerprints; a SwiftUI-only change should not invalidate NativeAOT. Artifacts, checksums, provenance and logs stay local in `~/PackwrightX-Artifacts/{Latest,Previous-Builds,Logs}`. Do not run the launcher while working in Codex because it compiles. Phase 2 edits affect backend (`Exports.cs` and Pkg source), ABI and frontend fingerprints; the exact cache result awaits the user's build.

The local relocated checkout's existing caches and Git history were preserved. Let the user's launcher fetch the pushed development branch; no cache cleanup is needed. Keep output outside Git.

## Required validation after user build

1. Review local launcher log for NativeAOT and Swift diagnostics without suppression. Confirm ABI 2 C symbols, ARM64 architecture, embedded dependencies and actual app Mach-O minimum iOS version.
2. Record commit hash, artifact/build identifier, checksum and toolchain in `TESTING.md`.
3. Device-test full metadata display and PFS inspection.
4. Test extraction to internal Files and USB-C Files destinations; measure peak memory, speed and ETA; cancel during a large file; verify staging cleanup and output publication.
5. Test insufficient and unknown capacity, existing destination, write failure and diagnostic export. Inspect logs for privacy.
6. Update all seven development docs for each meaningful result, failure or root cause. No game files in logs or Git.

## Repository documentation and session rules

Read `AGENTS.md`, then the seven files under `docs/development/` before changing code. Update `STATUS.md`, `CHANGELOG.md`, `ARCHITECTURE.md`, `FINDINGS.md`, `TESTING.md`, `ROADMAP.md` and this handoff alongside every meaningful change. Distinguish user-reported, source-reviewed, compiled, and device-verified evidence. Record exact commit IDs after they exist via a follow-up doc update. No CI or compilation unless the user authorizes it; current explicit instruction is that the user will run the local build launcher.
