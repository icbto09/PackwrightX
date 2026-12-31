# Development changelog

Chronological record of PackwrightX development work. Validation status distinguishes static checks from builds and device results. Never include game files or secrets in this log.

## 2026-12-30 — Record successful Files-mediated RecompileX integration

- **Commit:** `5e810d4d24f8a7fbff180fbf5f59c141432d5da5` (`Record PackwrightX RecompileX device milestone [skip ci]`).
- **Affected files:** all seven `docs/development/` files and `docs/IOS_PHASE1.md`.
- **Rationale:** record the user's physical-iPhone end-to-end milestone, preserve the current source and local artifact baseline, and keep the remaining extraction/storage/memory/offline checks distinct.
- **Changes:** recorded successful extraction of the 33.91 GB PRAGMATA FPKG in 200 seconds, `eboot.bin` and `sce_sys` acceptance by RxProbe, 830 verified compiler-cache hits and 10 misses, successful native conversion and IPA packaging, `Game.dylib` size 1,190,029,160 bytes, IPA size 410,643,872 bytes, replacement of existing PRAGMATA game data, and reproduction of startup logos, main menu, and in-game rendering. Classified this as a successful Files-mediated Phase 3 workflow; no integration code, API, dependency, or build was added by this documentation change. Device/app/build/source identifiers and artifact hashes were not supplied; package and IPA remain outside Git.
- **Validation:** user-reported physical-device results recorded as supplied; documentation consistency and `git diff --check` only. No build, CI, signing, or artifact inspection was performed in this session.
- **Readiness:** preserve the existing source and reported IPA baseline. Do not initiate further builds. Extraction parity, memory, cancellation/recovery, external USB-C storage, and offline-isolation tests remain outstanding.

## 2026-12-30 — Record Phase 2 physical-device extraction milestone and plan Phase 3

- **Commit:** `3e98dd3d9b9710cb24fe177b5a83739eba5a3bab` (`Record PackwrightX Phase 2 device extraction [skip ci]`).
- **Affected files:** all seven `docs/development/` files and `docs/IOS_PHASE1.md`.
- **Rationale:** preserve the existing Phase 2 implementation as the stable source baseline, record the user's successful extraction report with its evidence limits, and prepare a reviewable RecompileX integration plan without implementation.
- **Changes:** recorded user-reported extraction of a 33.91 GB PRAGMATA FPKG in 200 seconds, an estimated source-package-equivalent rate of 169.55 MB/s, 17 top-level items in Files, no recorded diagnostic errors, and successful diagnostic-log export. Documented that device/build identifiers, tested source revision, item-level output, and log contents were not supplied. Added a Phase 3 review plan based on a local folder handoff and RecompileX's documented `eboot.bin` plus `sce_sys` input convention; no supported PackwrightX/RecompileX API was found in the reviewed docs.
- **Validation:** documentation and source references reviewed; `git diff --check` is the only local validation. No compilation, device action, test, signing, CI, or RecompileX implementation was performed in this session.
- **Readiness:** Phase 2 is a preserved working baseline with a user-reported successful extraction, but memory, cancellation/recovery, USB-C storage, and extraction parity are outstanding. Phase 3 requires plan review before implementation or another build.

## 2026-12-30 — Fix iOS 17 SwiftUI accessibility modifier

- **Commit:** `a9a255efe88a5688e0d2f4a44151d100616c2535` (`Fix iOS 17 SwiftUI accessibility modifier [skip ci]`).
- **Base/build reviewed:** `669dba47e4941b07ee51b52fdb342d10b63499b1` (`Record PackwrightX hardening commit [skip ci]`), user-reported local build.
- **Affected files:** `ios/PackwrightX/ContentView.swift` and all seven `docs/development/` files plus `docs/IOS_PHASE1.md`.
- **Rationale:** remove the unsupported `Text.accessibilityLiveRegion` modifier found by the first Phase 2 SwiftUI build while keeping the existing readable status text and progress accessibility label/value.
- **Changes:** removed `.accessibilityLiveRegion(.polite)`. Static review found the remaining SwiftUI APIs align with the iOS 17 deployment target; `ContentUnavailableView` is the newest API in this view and is available at that target. The frontend-only edit does not touch backend sources, build scripts, NativeAOT artifacts, or caches.
- **Validation:** the user reports that NativeAOT compilation and framework packaging succeeded at `669dba47e4941b07ee51b52fdb342d10b63499b1`, then Swift compilation failed at `ContentView.swift:249:22` with `value of type 'Text' has no member 'accessibilityLiveRegion'`. Build identifier and full local log were not supplied. The modifier removal itself is not compiled. No build, test, or CI was run in this session.
- **Readiness:** ready for the user's next local incremental build; NativeAOT/framework cache reuse remains to be confirmed by that run.

## 2026-12-30 — Phase 2 extraction completeness and polling hardening

- **Commit:** `085a69f5cac8761d1176142b96f0b6ac52a3d67d` (`Harden PackwrightX Phase 2 extraction [skip ci]`).
- **Base:** `5f79f3de31c7fe7018c318222722f2cc64df47ea` (`ios-development` before this work session).
- **Affected files:** `src/Packwright.Pkg/Reader/PkgPackage.cs`, `native/PackwrightX.NativeAOT/Exports.cs`, `ios/NativeABI/PackwrightXNative.h`, `ios/PackwrightX/BackendClient.swift`, `ios/PackwrightX/ContentView.swift`, `docs/IOS_PHASE1.md`, and all seven `docs/development/` files.
- **Rationale:** make extraction match desktop output and preserve Files access through actual worker termination; close response-growth, polling and path-containment edge cases before the user's next local build.
- **Changes:** ABI 3 serializes source-generated JSON through `Utf8JsonWriter` and the existing capped writer; Swift retries changing capacities, missing terminators, and decode failures at most four times. Cancellation/error cleanup now uses a C ABI terminal wait that blocks for up to 30 seconds per call without reserializing progress. The UI watchdog detects five minutes without observable progress and a 24-hour maximum. Extraction includes desktop `includeMetadata: true`, creates all indexed directories including empty ones and a `sce_sys` root, checks canonical relative path containment, uses a GUID-bound staging marker and exclusive destination lock, and removes only matching marker-owned abandoned stages. Build launcher, fingerprints, caches, offline design, and signing settings were untouched.
- **Validation:** source inspection and `git diff --check` only. No test, NativeAOT publish, Swift/Xcode build, IPA packaging, CI, or device action was run. ABI 3 and terminal waiting are uncompiled. A native I/O call that cannot return may keep the terminal wait and security-scoped access alive; see `FINDINGS.md`.
- **Readiness:** source is prepared for the user's next local launcher build. RecompileX folder layout is source-aligned with its documented `eboot.bin` root plus `sce_sys` convention but not yet device- or RecompileX-tested.

## 2026-12-30 — Phase 2 PFS inspection and streaming extraction source

- **Commit:** `92dca0fc412608ff6258010e9270d4e69aa746ef` (`Implement PackwrightX Phase 2 extraction [skip ci]`).
- **Documentation hash follow-up:** `59050b6536d839ce740109510c2069eb96ad723b` (`Record PackwrightX Phase 2 commit [skip ci]`), pushed to `origin/ios-development`.
- **Base:** `e8baba77d2fed4d96fba9039feb346aa20ed371a` (`ios-development` before this change).
- **Affected files:** `native/PackwrightX.NativeAOT/Exports.cs`, `ios/NativeABI/PackwrightXNative.h`, `ios/PackwrightX/BackendClient.swift`, `ios/PackwrightX/ContentView.swift`, `ios/PackwrightX/DiagnosticLog.swift`, `src/Packwright.Pkg/Reader/PkgPackage.cs`, `AGENTS.md`, `docs/IOS_PHASE1.md`, and all seven `docs/development/` files.
- **Rationale:** begin Phase 2 with the existing package engine, retain bounded streaming and cancellation, expose Files storage safely, and record the successful prior physical-device metadata test without claiming Phase 2 verification.
- **Changes:** ABI 2 adds full PFS file/directory inspection and opaque extraction start/progress/cancel/release operations. Swift displays every metadata entry, all PFS paths, destination capacity checks, progress/speed/ETA, cancellation and diagnostic export. Files URLs use security scopes and `NSFileCoordinator` around reads plus a destination-folder write held during extraction. Existing `PkgPackage.ExtractTo` retains staging/publish behavior, checks cancellation around each 1 MiB read, and reports cleanup failures. JSON output is capped at 64 MiB; total memory still scales with the PFS index/DTO/UI entries. The local launcher and build script are unchanged.
- **Device evidence:** the user reports a physical-device parse of 33.91 GB PRAGMATA FPKG (`PPSA02530`), format v3, and 28 entries with filenames, sizes and encryption flags. Device/iOS/build identifiers were not supplied. This validates the prior metadata feature only.
- **Validation:** source review and documentation consistency only. `git diff --check` passed. No .NET publish, NativeAOT/Xcode build, IPA packaging, CI, storage-provider test, extraction/cancellation test, or memory measurement was started. ABI 2 symbol/link/AOT and all runtime behavior remain unverified for the user's local launcher build.
- **Readiness:** source is prepared for the user's first Phase 2 build with `~/packwrightx-build.sh`; this is not a verified binary. External USB-C, capacity reporting, throughput, ETA, cancellation cleanup and diagnostic export remain device-test items.

## 2026-12-30 — Correct relocated checkout remote and record Terminal access evidence

- **Commit:** `a30a8934a750ab5970bb7711a1f663578ddb9065` (`Document PackwrightX terminal checkout fix [skip ci]`).
- **Base:** `c3b5c248da47ac047ffd6ada18d3f0da25c06e41` (`ios-development` before this documentation update).
- **Affected files:** `docs/development/STATUS.md`, `CHANGELOG.md`, `FINDINGS.md`, `TESTING.md`, and `HANDOFF.md`; local Git remote configuration in `~/Developer/PackwrightX/.git/config`.
- **Rationale:** make the relocated build checkout independent of the protected Codex path and record the evidence behind the Terminal permission fix.
- **Changes:** changed `origin` from the local Codex checkout path to `https://github.com/icbto09/PackwrightX.git`; fetched `ios-development` successfully and confirmed a clean fast-forward state. Documented the initial local-clone remote mistake and its correction, the Codex ACL metadata, and the limits of the Terminal UI check.
- **Validation:** GitHub fetch exited successfully and reported up-to-date at `c3b5c248da47ac047ffd6ada18d3f0da25c06e41`; branch remained clean. No build, compilation, signing, or CI.
- **Readiness:** the installed launcher now fetches GitHub directly and resolves under `~/Developer/PackwrightX`.

## 2026-12-30 — Relocate Mac build checkout outside Codex workspace

- **Commit:** `f8ba01185e89ffd1ca5c1991bb4ea179b87a5689` (`Document PackwrightX checkout relocation [skip ci]`).
- **Base:** `7a91d946f7d263d675819b6b8be9cbbb8741a399` (`ios-development` before this update).
- **Affected files:** `AGENTS.md`, `docs/IOS_PHASE1.md`, and all seven `docs/development/` files; local clone at `~/Developer/PackwrightX`; local launcher symlink `~/packwrightx-build.sh`.
- **Rationale:** resolve the user's Terminal `Operation not permitted` report without broadening macOS privacy permissions or weakening ACLs.
- **Changes:** inspected the old symlink and path; created a local clone with full Git history at `~/Developer/PackwrightX`; copied the ignored `.build`, generated framework, and NativeAOT/Pkg `bin` and `obj` caches; repointed the home launcher symlink. The local clone initially inherited the protected Codex path as `origin`; this was corrected and documented in commit `a30a8934a750ab5970bb7711a1f663578ddb9065`. The Codex workspace checkout remains available for Codex edits.
- **Validation:** clean branch and exact commit match; launcher symlink readable/executable; `bash ~/packwrightx-build.sh --help` exited 0 with the shell in the relocated checkout; SHA-256 comparisons passed for the existing IPA, NativeAOT dylib, framework binary, and stage-marker files. No ACLs or broad permissions were changed. No build or CI ran. Direct Terminal UI interaction was blocked by the computer-use tool policy, so actual user Terminal execution remains to be confirmed by the user's next normal build.
- **Readiness:** launcher now resolves under `~/Developer`, outside the protected Codex workspace. The first normal launcher run remains user-started and will test Terminal's full Git/build path.

## 2026-12-30 — Local launcher and artifact management

- **Commit:** `f369a528c8e63aa95380d020f86cf1c789890fa5` (`Add local PackwrightX build launcher [skip ci]`).
- **Base:** `bd1e2b58192a51290786b02f39eaf33d61037cf6` (`ios-development` before this update).
- **Affected files:** `scripts/packwrightx-build.sh`, `scripts/build-ios-ipa.sh`, `README.md`, `AGENTS.md`, `docs/IOS_PHASE1.md`, and all seven `docs/development/` files; local installation at `~/packwrightx-build.sh` and local directories under `~/PackwrightX-Artifacts/`.
- **Rationale:** provide a safe one-command local build path with resumable stages and durable, auditable IPA artifacts while keeping all build output on the Mac mini.
- **Changes:** the launcher checks a clean `ios-development` checkout, fetches and fast-forwards only, rejects ahead/diverged history, serializes builds with a lock, invokes the existing unsigned IPA workflow, logs live Terminal output, and stages checksum/provenance sidecars before promoting `Latest`. Successful prior artifacts move to `Previous-Builds`; failures before promotion leave them intact. The build script now uses backend, framework, and frontend fingerprint layers so SwiftUI-only edits do not invalidate NativeAOT. Since the existing native marker is from the former combined scheme, the first user build is expected to republish NativeAOT once and seed the new backend cache. README and required development records describe the command and limitations.
- **Validation:** both scripts passed `bash -n`; `~/packwrightx-build.sh --help` exited before Git/lock/build setup; the installed symlink and empty artifact directories were checked; `git diff --check` passed. No normal launcher invocation, launcher Git fetch, compilation, signing, IPA packaging, CI, or device test. First real launcher/artifact flow remains unverified by design.
- **Readiness:** installed launcher is ready for the user's first Terminal build. The resulting IPA remains unsigned and requires a later sideload re-signing step before iOS installation.

## 2026-12-30 — Unsigned SwiftUI integration and IPA packaging

- **Commit:** `2e5a89868901e5a32c709bdd901605da870bf45c` (`Build unsigned PackwrightX iOS app [skip ci]`).
- **Base:** `251bd45284bee49997b7258d8351ae1481c6054b` (`ios-development` before this update).
- **Affected files:** `ios/PackwrightX.xcodeproj/project.pbxproj`, `scripts/build-ios-ipa.sh`, `AGENTS.md`, `docs/IOS_PHASE1.md`, and all seven `docs/development/` files.
- **Rationale:** complete the authorized Swift 6 iOS app/framework link, verify the actual ARM64 Mach-O deployment versions and embedded framework dependency, preserve resumable build stages, and provide an unsigned IPA package for a future sideloading re-signer without setting up Apple signing.
- **Changes:** added `FRAMEWORK_SEARCH_PATHS=$(PROJECT_DIR)/Frameworks`; configured generated launch screen and supported iPhone/iPad orientations; added `--unsigned-app-only` and `--unsigned-ipa` modes with `CODE_SIGNING_ALLOWED=NO`, separate build/package fingerprints, architecture and Mach-O checks, and `Payload/PackwrightX.app` packaging. Documented that the unsigned IPA must be re-signed before installation.
- **Validation:** `bash scripts/build-ios-ipa.sh --unsigned-ipa` succeeded. Swift linked both C symbols from the embedded framework; no Swift concurrency diagnostics appeared. App Mach-O minos is 17.0, framework Mach-O minos is 12.2, both SDK 27.3 and arm64. The IPA passed `unzip -tq` and has no code signature. Repeating the command skipped all four build/package stages. One visible AppIntents metadata warning remains because no AppIntents framework is used. Exact Xcode/build/artifact IDs and failed first attempt are in `TESTING.md` and `FINDINGS.md`.
- **Readiness:** Xcode link/package stage passes. The archive is not directly installable; a sideloading tool must re-sign it. No iPhone installation, functional package test, Apple signing setup, provisioning, signed IPA export, or CI was performed.

## 2026-12-30 — First NativeAOT publish and framework validation

- **Commit:** `073512ada1298eaddf79cb71f4e1ef67a89c20e4` (`Validate PackwrightX NativeAOT framework [skip ci]`).
- **Base:** `72633786b3f8bb3c7f52bc79b6e690ace392dbf2` (`ios-development` before this update).
- **Affected files:** `native/PackwrightX.NativeAOT/Exports.cs`, `src/Packwright.Pkg/Util/MemoryMapped.cs`, `scripts/build-ios-ipa.sh`, `AGENTS.md`, `docs/IOS_PHASE1.md`, and all seven `docs/development/` documents.
- **Rationale:** complete the authorized first `ios-arm64` NativeAOT publish, resolve all compile/AOT diagnostics without suppression, correct the framework packaging failure, and record binary/ABI/dependency evidence while keeping the full IPA and signing stages deferred.
- **Changes:** imported the C interop namespace for `UnmanagedCallersOnly`; moved memory-reader marshaling to generic `Marshal` overloads with dataflow annotations; removed the invalid `LC_RPATH` rewrite while retaining the framework install-ID rewrite. Desktop memory-reader behavior is unchanged; the annotations expose the native-constructor preservation requirement to trimming analysis.
- **Validation:** final `bash scripts/build-ios-ipa.sh --native-only` succeeded with no warnings/errors. `file`, `lipo`, `nm`, `otool`, and framework `plutil` checks passed. The repeat run skipped native publish and framework packaging. Build fingerprint `ae98f16eb77345267b1b4bc14fed1303d5f7df7772e5628756b02f7f972e4019`; framework SHA-256 `58c6b8a4aaae570ab6603e7ce76fbe4614316d58c9bdb335db805069bff55d95`. No Xcode app build, signing, IPA export, device test, or CI ran. Failed attempts and causes are recorded in `FINDINGS.md`.
- **Readiness:** NativeAOT compile/framework stage passes. Ready for an unsigned SwiftUI/Xcode integration check after explicit authorization. Full IPA/signing remains deferred and unvalidated.

## 2026-12-30 — ARM64 .NET toolchain and NativeAOT preflight

- **Commit:** `04bb57a9808da083d04beccf0a3c076861d49e67` (`Prepare PackwrightX NativeAOT preflight [skip ci]`).
- **Base:** `2116955e2254daf0b4709bfff199c71c3938849f` (`ios-development` before this update).
- **Affected files:** `scripts/build-ios-ipa.sh`, `ios/PackwrightX/DiagnosticLog.swift`, `ios/PackwrightX/ContentView.swift`, `AGENTS.md`, `docs/IOS_PHASE1.md`, and all seven documents in `docs/development/`.
- **Rationale:** prepare an accurate resumable NativeAOT stage, avoid persisting selected package paths through exception text, and record the installed ARM64 toolchain while holding all compilation until explicit authorization. Apple signing and full IPA work remain deferred until the backend validates.
- **Changes:** installed the official .NET SDK `10.0.405` to `/Users/nickolaswoodfy/.dotnet`; updated the script to discover that user-local installation. Fingerprinting now hashes the native project, referenced `src/Packwright.Pkg` project tree, Swift/ABI/Xcode inputs, script, and bundled license files, with generated folders and binaries excluded. Diagnostic failures now record operation and error type only; detailed error text remains UI-only.
- **Validation:** SDK version and `--list-sdks` report `10.0.405`; `dotnet --info` reports RID `osx-arm64` and host architecture `arm64`; `file` and `xcrun lipo -archs` also report ARM64. Shell syntax and diff whitespace checks passed. The exact fingerprint file-list check selected 67 files, included `PkgPackage.cs`, and found no generated paths or binary artifacts. Logging call-site review found localized descriptions only in UI assignments, not persisted messages. Initial Swift syntax check remains the only Swift parser evidence; it was not rerun. No restore, compile, publish, Xcode build, signing setup, IPA export, device test, or CI was run. The immediate documentation follow-up records this exact source commit; its own hash is available in the final session report.
- **Readiness:** prepared for a first NativeAOT-only compilation after explicit authorization. NativeAOT compatibility is unverified. Do not configure signing or run the full IPA workflow until backend validation passes.

## 2026-12-30 — Phase 1 foundation and documentation bootstrap

- **Commit:** `44df69a6bf341b5b2148500b3756d876edb2342f` (`Add PackwrightX iOS Phase 1 foundation [skip ci]`).
- **Base:** `f5d7c3bd7254d04638d281331a56ea3998f55080` (`main` / `origin/main` at preparation time).
- **Affected files:** `.gitignore`, `README.md`, `AGENTS.md`, `docs/IOS_PHASE1.md`, all seven files under `docs/development/`, `native/PackwrightX.NativeAOT/PackwrightX.NativeAOT.csproj`, `native/PackwrightX.NativeAOT/Exports.cs`, `ios/PackwrightX.xcodeproj/project.pbxproj`, `ios/PackwrightX.xcodeproj/xcshareddata/xcschemes/PackwrightX.xcscheme`, `ios/NativeABI/Info.plist`, `ios/NativeABI/PackwrightXNative.h`, `ios/NativeABI/module.modulemap`, `ios/ExportOptions.plist`, all four `ios/PackwrightX/*.swift` files, and `scripts/build-ios-ipa.sh`.
- **Rationale:** establish a native SwiftUI shell, a narrow NativeAOT C interface to the existing package engine, local metadata parsing/logging, a resumable macOS IPA workflow, and permanent development records without rewriting the desktop UI or processing engine.
- **Implementation:** NativeAOT shared iOS framework exports ABI version and a two-call UTF-8 JSON metadata function. The Swift app selects a file using the system importer and invokes the C ABI. The native project references `Packwright.Pkg` directly and disposes the opened package. Build script has native-only and full IPA modes. GPL and third-party notices are bundled into the app.
- **Validation:** `bash -n` passed; `plutil -lint` passed for the app framework plist, export plist, and Xcode project; Swift frontend syntax parsing passed; `xcodebuild -list` recognized the `PackwrightX` target/scheme; `git diff --check` passed. **Not run:** .NET compilation/publish, NativeAOT analysis, Xcode build/archive, IPA export, device run, automated test suite, or CI.
- **Readiness:** not ready for first NativeAOT publish because .NET 10 is absent. End-to-end IPA also lacks a configured signing identity/team. See `STATUS.md`, `FINDINGS.md`, and `TESTING.md`.

## 2026-12-30 — Toolchain and source audit discoveries

- **Commit:** recorded with the Phase 1 bootstrap commit; this entry is part of the same initial change.
- **Affected files:** `docs/IOS_PHASE1.md`, `docs/development/ARCHITECTURE.md`, `docs/development/FINDINGS.md`, `docs/development/TESTING.md`, `docs/development/STATUS.md`.
- **Rationale:** retain exact audit scope, toolchain evidence, known risks, and unsuccessful environment operations so future sessions do not treat unbuilt code as proven.
- **Evidence:** Xcode 27.3 build 27C47, iOS SDK 27.3, Swift 6.4.4; `dotnet` command absent; code-signing identity query returned zero. The desktop app uses Avalonia; UFS2 contains Windows `kernel32.dll` raw-drive P/Invoke; Core has SkiaSharp/BCnEncoder references and network/console services; the initial NativeAOT project avoids those by referencing `Packwright.Pkg` directly.
- **Validation:** source searches and project-file review only for backend compatibility. NativeAOT compatibility remains unverified until a real publish.

## Commit-hash maintenance note

The source/documentation bootstrap commit is recorded above. A commit cannot contain its own final object ID, so documentation-only ledger follow-ups are identified by Git history and the final session report; the next development ledger update should include their exact hashes.
