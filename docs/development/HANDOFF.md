# PackwrightX development handoff

Updated 2026-12-30. Read `AGENTS.md` and all seven files in `docs/development/` before making the next change. The user reports successful Files-mediated Phase 3 integration on a physical iPhone, including RecompileX conversion, IPA packaging, and runtime rendering. Preserve the existing Phase 2 source baseline and reported local IPA; do not add integration code or initiate another build. Extraction parity, memory, cancellation/recovery, external storage, and offline isolation remain untested.

## Goal and constraints

PackwrightX is a native SwiftUI iOS frontend around the existing C# package engines. Deploy .NET 10 NativeAOT as an ARM64 C-compatible framework, with no JIT and local processing. Preserve desktop behavior, GPL-3.0 and attribution to [itsmemac/Packwright](https://github.com/itsmemac/Packwright). The user has reported a successful Files-mediated RecompileX handoff; keep this separate-app boundary and do not add direct integration code without a separate need. Never commit game files, user data, credentials, signing material, or sensitive diagnostics.

The user authorized documentation updates and a `[skip ci]` commit/push. They explicitly requested no unnecessary integration code or further build. No compilation or CI was authorized for this documentation task. Do not run the local launcher, `dotnet`, Xcode, test, or CI commands. Do not configure Apple signing. Keep the single-script workflow and local caches.

## Repository and state

- Repository: `https://github.com/icbto09/PackwrightX`, branch `ios-development`, upstream project `https://github.com/itsmemac/Packwright`.
- Baseline: `f5d7c3bd7254d04638d281331a56ea3998f55080`.
- Previously committed source before this hardening: `92dca0fc412608ff6258010e9270d4e69aa746ef`; docs follow-up `59050b6536d839ce740109510c2069eb96ad723b`.
- Previous hardening source commit: `085a69f5cac8761d1176142b96f0b6ac52a3d67d`; doc hash follow-up `669dba47e4941b07ee51b52fdb342d10b63499b1`.
- User-reported build was made at commit `669dba47e4941b07ee51b52fdb342d10b63499b1`: NativeAOT compilation and framework packaging succeeded, then Swift compilation failed on `ContentView.swift:249:22`, `value of type 'Text' has no member 'accessibilityLiveRegion'`.
- Correction commit: `a9a255efe88a5688e0d2f4a44151d100616c2535` (`Fix iOS 17 SwiftUI accessibility modifier [skip ci]`) removes that modifier. The correction itself was not compiled in its original session; the later device extraction report does not identify the tested source revision. The correction touched `ContentView.swift` and development docs only; no backend/build-script sources changed.
- Stable Phase 2 source baseline to preserve: `a9a255efe88a5688e0d2f4a44151d100616c2535`. The user later reported successful physical-device extraction, but did not provide the tested app/build ID or source revision, so do not claim this exact commit was tested.
- The new Phase 3 report also omits the tested app/build/source identifiers. Treat it as user-reported device evidence; do not infer that generated artifacts correspond to a specific Git commit.
- Required dev docs: `STATUS.md`, `CHANGELOG.md`, `ARCHITECTURE.md`, `FINDINGS.md`, `TESTING.md`, `ROADMAP.md`, and this `HANDOFF.md`. `AGENTS.md` makes these requirements mandatory.

## Implemented source design and current Phase 2 evidence

- Native C ABI is version 3. JSON uses source-generated `JsonTypeInfo<T>` with `Utf8JsonWriter` and a capped `IBufferWriter<byte>` (64 MiB). Swift retries a fresh size query/write at most four times for capacity growth, missing NUL termination, or decode errors. Oversize is explicit.
- The user reports ABI 3 NativeAOT compilation and framework packaging succeeded at commit `669dba47e4941b07ee51b52fdb342d10b63499b1`; SwiftUI compilation then failed on `Text.accessibilityLiveRegion(.polite)`. That modifier was removed. The later extraction report confirms a working app was used but does not identify its source revision.
- PFS inspection returns files, directories, and total extraction bytes including exported metadata. Swift shows every metadata row and provides Files package/destination pickers, capacity check, progress/speed/ETA, cancellation, and diagnostic export.
- Extraction calls the existing `PkgPackage.ExtractTo(... includeMetadata: true)`, as the desktop `Ps5PackageExtraction` service does. It streams PFS payload through a 1 MiB buffer, creates empty indexed directories, writes real metadata entries under `sce_sys`, and returns the title's PFS root directly in the content-ID-named output folder. The user reports that RxProbe accepted PackwrightX's Files-extracted PRAGMATA folder with `eboot.bin` and `sce_sys`, and the RecompileX conversion/runtime milestone succeeded. This confirms that reported title flow; missing files are not synthesized and broader extraction parity is still unverified.
- Output destination must not exist and is guarded by a per-destination `CreateNew`/delete-on-close lock. A fresh GUID sibling stage has a matching GUID marker; recovery removes only exact marker-owned, non-symlink stage directories. Stale locks fail closed. Errors/cancellation clean the active stage and expose cleanup failure. Canonical `Path.GetFullPath`/`Path.GetRelativePath` checks reject paths escaping the stage. Unmarked orphan folders are retained; a crash before marker creation or after marker removal but before move can leave one.
- Swift security-scoped source and destination URLs and `NSFileCoordinator` coordination remain alive until the native operation is terminal. Progress JSON polling runs at 250 ms, with a five-minute no-observable-progress timeout and a 24-hour maximum; on error/watchdog it requests cancellation. `pwx_pkg_extract_wait_terminal` waits up to 30 seconds per call on a native completion signal, without JSON serialization. If OS I/O never returns, the wait may remain active; releasing access earlier would risk the native worker losing its files.
- Memory caveat: package index/DTO/decoded UI state scales with entry count. PFS content is streamed. Each metadata entry still uses the engine's existing `ReadEntry` byte-array method, so one individual large metadata entry can use corresponding memory. No measurement exists.

- New user-reported device result: a 33.91 GB PRAGMATA FPKG extracted in 200 seconds; Files showed an output folder with 17 top-level items; no diagnostic errors were recorded; diagnostic-log export succeeded. The derived rate is 169.55 MB/s source-package-equivalent and is not measured destination write speed. Device, iOS, app/build/source IDs, item-level output, and log contents are unknown.
- Preserve this implementation as the Phase 2 baseline. The report does not close peak-memory, cancellation, USB-C/external Files, interrupted-operation recovery, capacity-edge, or exact desktop extraction parity tests. No further build is needed for this documentation update.

## Phase 3 Files-mediated RecompileX outcome

The user reports that PackwrightX extracted the 33.91 GB PRAGMATA FPKG on a physical iPhone in 200 seconds; `eboot.bin` and `sce_sys` were present and RxProbe accepted the folder. RxProbe reported 830 verified compiler-cache hits and 10 misses. RecompileX completed native conversion and IPA packaging: `Game.dylib` was 1,190,029,160 bytes and the generated IPA was 410,643,872 bytes. The user replaced existing PRAGMATA game data with PackwrightX's extraction and reproduced startup logos, the main menu, and in-game rendering.

This is a successful Files-mediated handoff for the reported PRAGMATA flow. It does not mean PackwrightX gained a direct RecompileX API or integration code. Keep conversion and player behavior in RecompileX. Do not copy the game data, dylib, or IPA into this repository. The device model, OS, source/build identifiers, artifact hashes, and detailed logs are unknown. Offline isolation was not reported or tested.

## Outstanding tests (no build requested)

No additional build is needed for this documentation change, and the user asked to preserve the working implementation. Remaining Phase 2/3 validation: compare full extraction output to desktop output; measure peak memory; test cancellation, terminal wait, and interrupted-stage recovery; test external USB-C Files storage and capacity failures; and explicitly test offline isolation (for example, Airplane Mode). Record exact device/OS/build/source IDs if available. Keep the reported IPA and all game data local.

## Toolchain and prior verification

Mac mini toolchain last checked 2026-12-30: ARM64 .NET SDK 10.0.405 under `/Users/nickolaswoodfy/.dotnet`; Xcode 27.3 build 27C47; iOS SDK 27.3; Swift 6.4.4. Historical ABI 1 NativeAOT and unsigned Xcode/IPA build passed. The app Mach-O minimum was iOS 17.0 and arm64; the prior framework was arm64 and Apple-system-only. The user reports ABI 3 NativeAOT compile and framework packaging passed, followed by a later successful physical-device extraction, but exact ABI 3 symbol evidence and the extraction binary identity are unavailable. No signing identity was configured. One visible nonfatal AppIntents metadata warning existed in the old Xcode build.

The user reports a successful Phase 1 metadata test and later Phase 2/3 end-to-end flow on the same PRAGMATA package. Details and open tests are listed above; device/iOS/app build identifiers were not provided.

## Launcher, caches, and artifacts

Mac build checkout is `~/Developer/PackwrightX`, outside the protected Codex workspace. Persistent launcher is `~/packwrightx-build.sh`, resolving to tracked `scripts/packwrightx-build.sh`. The launcher rejects dirty/conflicting histories, fetches and fast-forwards `origin/ios-development` only, invokes `scripts/build-ios-ipa.sh --unsigned-ipa`, keeps output visible, prevents concurrent launches, and archives local artifacts under `~/PackwrightX-Artifacts/{Latest,Previous-Builds,Logs}`. It keeps backend, framework, and frontend fingerprints separate. Do not alter or invoke it for this source task. No artifacts go to GitHub.

## Required documentary discipline

For every meaningful code change, build, test, failure, or discovery, update all seven development docs in the same session. Separate user-reported facts, source-review facts, compiled evidence, and device evidence. Record unsuccessful approaches/root causes. Keep `STATUS.md` concise. Use `[skip ci]` in commits. Record the user's successful device report as functional evidence, but do not infer its source commit, build identifier, or binary properties when they were not supplied.
