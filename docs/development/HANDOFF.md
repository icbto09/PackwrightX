# PackwrightX development handoff

Updated 2026-12-30. Read `AGENTS.md` and all seven files in `docs/development/` before making the next change. The current task is the iOS 17 SwiftUI compile correction after the first user-started ABI 3 build completed NativeAOT and framework packaging but failed in `ContentView.swift`.

## Goal and constraints

PackwrightX is a native SwiftUI iOS frontend around the existing C# package engines. Deploy .NET 10 NativeAOT as an ARM64 C-compatible framework, with no JIT and local processing. Preserve desktop behavior, GPL-3.0 and attribution to [itsmemac/Packwright](https://github.com/itsmemac/Packwright). Keep future RecompileX support behind an adapter/capability seam. Never commit game files, user data, credentials, signing material, or sensitive diagnostics.

The user explicitly authorized source changes and a `[skip ci]` commit/push, but explicitly prohibited compilation and CI for this correction. Do not run the local launcher or `dotnet`, Xcode, test, or CI commands. Do not configure Apple signing. Keep the single-script workflow and local caches.

## Repository and state

- Repository: `https://github.com/icbto09/PackwrightX`, branch `ios-development`, upstream project `https://github.com/itsmemac/Packwright`.
- Baseline: `f5d7c3bd7254d04638d281331a56ea3998f55080`.
- Previously committed source before this hardening: `92dca0fc412608ff6258010e9270d4e69aa746ef`; docs follow-up `59050b6536d839ce740109510c2069eb96ad723b`.
- Previous hardening source commit: `085a69f5cac8761d1176142b96f0b6ac52a3d67d`; doc hash follow-up `669dba47e4941b07ee51b52fdb342d10b63499b1`.
- User-reported build was made at commit `669dba47e4941b07ee51b52fdb342d10b63499b1`: NativeAOT compilation and framework packaging succeeded, then Swift compilation failed on `ContentView.swift:249:22`, `value of type 'Text' has no member 'accessibilityLiveRegion'`.
- Correction commit: `a9a255efe88a5688e0d2f4a44151d100616c2535` (`Fix iOS 17 SwiftUI accessibility modifier [skip ci]`) removes that modifier. It remains uncompiled until the user's next local run. The correction touches `ContentView.swift` and development docs only; no backend/build-script sources changed.
- Required dev docs: `STATUS.md`, `CHANGELOG.md`, `ARCHITECTURE.md`, `FINDINGS.md`, `TESTING.md`, `ROADMAP.md`, and this `HANDOFF.md`. `AGENTS.md` makes these requirements mandatory.

## Implemented source design (Phase 2 build partially reported)

- Native C ABI is version 3. JSON uses source-generated `JsonTypeInfo<T>` with `Utf8JsonWriter` and a capped `IBufferWriter<byte>` (64 MiB). Swift retries a fresh size query/write at most four times for capacity growth, missing NUL termination, or decode errors. Oversize is explicit.
- The user reports ABI 3 NativeAOT compilation and framework packaging succeeded at commit `669dba47e4941b07ee51b52fdb342d10b63499b1`; SwiftUI compilation then failed on the removed `Text.accessibilityLiveRegion(.polite)` modifier. Current Swift correction has not been rebuilt.
- PFS inspection returns files, directories, and total extraction bytes including exported metadata. Swift shows every metadata row and provides Files package/destination pickers, capacity check, progress/speed/ETA, cancellation, and diagnostic export.
- Extraction calls the existing `PkgPackage.ExtractTo(... includeMetadata: true)`, as the desktop `Ps5PackageExtraction` service does. It streams PFS payload through a 1 MiB buffer, creates empty indexed directories, writes real metadata entries under `sce_sys`, and returns the title's PFS root directly in the content-ID-named output folder. RecompileX's iOS guide describes an input title folder with `eboot.bin` and `sce_sys`; no RecompileX runtime test has been performed and missing files are not synthesized.
- Output destination must not exist and is guarded by a per-destination `CreateNew`/delete-on-close lock. A fresh GUID sibling stage has a matching GUID marker; recovery removes only exact marker-owned, non-symlink stage directories. Stale locks fail closed. Errors/cancellation clean the active stage and expose cleanup failure. Canonical `Path.GetFullPath`/`Path.GetRelativePath` checks reject paths escaping the stage. Unmarked orphan folders are retained; a crash before marker creation or after marker removal but before move can leave one.
- Swift security-scoped source and destination URLs and `NSFileCoordinator` coordination remain alive until the native operation is terminal. Progress JSON polling runs at 250 ms, with a five-minute no-observable-progress timeout and a 24-hour maximum; on error/watchdog it requests cancellation. `pwx_pkg_extract_wait_terminal` waits up to 30 seconds per call on a native completion signal, without JSON serialization. If OS I/O never returns, the wait may remain active; releasing access earlier would risk the native worker losing its files.
- Memory caveat: package index/DTO/decoded UI state scales with entry count. PFS content is streamed. Each metadata entry still uses the engine's existing `ReadEntry` byte-array method, so one individual large metadata entry can use corresponding memory. No measurement exists.

## First next validation (user-owned)

The user runs `~/packwrightx-build.sh` in Terminal. The Swift correction is a frontend-only input, so the separated fingerprints should reuse matching NativeAOT/framework output; that cache behavior still needs confirmation in the local run. Record the commit, build identifier, and diagnostics. Verify Swift compilation and later the ABI 3 exports, ARM64, framework dependencies, and actual app Mach-O minimum. Resolve visible AOT/Swift concurrency errors rather than suppressing them. Do not run this build from Codex.

After build, the user can sideload the unsigned IPA using a local signer. Device checks should include metadata and PFS inspection; internal and USB-C Files destinations; `eboot.bin` and `sce_sys` layout; empty directories and nested metadata; capacity errors; progress/ETA; cancellation and stage cleanup; stale marked/unmarked folders; diagnostic export/privacy; memory and throughput. Record device model, iOS version, build identifier, and results. Do not include package paths or data in logs/docs.

## Toolchain and prior verification

Mac mini toolchain last checked 2026-12-30: ARM64 .NET SDK 10.0.405 under `/Users/nickolaswoodfy/.dotnet`; Xcode 27.3 build 27C47; iOS SDK 27.3; Swift 6.4.4. Historical ABI 1 NativeAOT and unsigned Xcode/IPA build passed. The app Mach-O minimum was iOS 17.0 and arm64; the prior framework was arm64 and Apple-system-only. The user reports ABI 3 NativeAOT compile and framework packaging also passed, but current ABI 3 SwiftUI integration has not. No signing identity was configured. One visible nonfatal AppIntents metadata warning existed in the old Xcode build.

The user reports a successful Phase 1 iPhone metadata test: a 33.91 GB PRAGMATA FPKG (`PPSA02530`), format v3, 28 entries. Device/iOS/app build identifiers were not provided. This does not test Phase 2.

## Launcher, caches, and artifacts

Mac build checkout is `~/Developer/PackwrightX`, outside the protected Codex workspace. Persistent launcher is `~/packwrightx-build.sh`, resolving to tracked `scripts/packwrightx-build.sh`. The launcher rejects dirty/conflicting histories, fetches and fast-forwards `origin/ios-development` only, invokes `scripts/build-ios-ipa.sh --unsigned-ipa`, keeps output visible, prevents concurrent launches, and archives local artifacts under `~/PackwrightX-Artifacts/{Latest,Previous-Builds,Logs}`. It keeps backend, framework, and frontend fingerprints separate. Do not alter or invoke it for this source task. No artifacts go to GitHub.

## Required documentary discipline

For every meaningful code change, build, test, failure, or discovery, update all seven development docs in the same session. Separate user-reported facts, source-review facts, compiled evidence, and device evidence. Record unsuccessful approaches/root causes. Keep `STATUS.md` concise. Use `[skip ci]` in commits. Do not declare this phase build-verified until the user's local build.
