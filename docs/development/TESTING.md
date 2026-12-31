# Testing and build record

## Current result

**User-reported Phase 1 physical-device metadata test passed.** The user reports opening a 33.91 GB PRAGMATA FPKG (`PPSA02530`), identifying format version 3, and receiving 28 metadata entries with filenames, sizes, and encryption flags. Device model, iOS version, app/build identifier, and diagnostic export were not supplied, so they are not inferred here.

**Phase 2 ABI 3 build result is partial and user-reported.** At commit `669dba47e4941b07ee51b52fdb342d10b63499b1`, NativeAOT compilation and framework packaging succeeded, then SwiftUI compilation failed on `ContentView.swift:249:22`: `value of type 'Text' has no member 'accessibilityLiveRegion'`. Correction commit `a9a255efe88a5688e0d2f4a44151d100616c2535` removes the modifier. The later successful device extraction indicates a working app was used, but does not identify whether that build included the correction or its exact source revision. Earlier complete SwiftUI/Xcode and IPA results below refer to ABI 1 and are historical; the prior unsigned IPA requires re-signing before installation.

**Later Phase 2 physical-device extraction is user-reported as successful.** This demonstrates a working app completed one extraction, but the tested app/build ID and source revision were not supplied; it cannot be mapped to the recorded failed build or the current source with certainty.

## Toolchain — 2026-12-30

| Check | Result | Evidence |
| --- | --- | --- |
| .NET SDK | Passed | `10.0.405`, installed at `/Users/nickolaswoodfy/.dotnet`. |
| .NET host | Passed | `dotnet --info`: RID `osx-arm64`, host runtime `10.0.16`, architecture `arm64`. |
| Xcode | Passed | Xcode 27.3, build 27C47; iOS SDK 27.3; Swift 6.4.4. |

## NativeAOT and framework

`bash scripts/build-ios-ipa.sh --native-only` completed with no AOT warnings/errors. See `FINDINGS.md` for initial errors/warnings and their fixes.

| Check | Result | Evidence |
| --- | --- | --- |
| Framework architecture | Passed | `file` and `xcrun lipo -archs` report arm64. |
| C exports | Passed for prior ABI 1 build | `nm -gU` reports `_pwx_abi_version` and `_pwx_pkg_read_metadata_json`. ABI 3 compilation/package succeeded per user report, but symbol inspection including `pwx_pkg_extract_wait_terminal` is not recorded. |
| Framework install ID | Passed | `otool -D`: `@rpath/PackwrightXNative.framework/PackwrightXNative`. |
| Framework dependencies | Passed | Apple system libraries/frameworks only; no CoreCLR/hostfxr. All listed dependencies are present in the iOS 27.3 SDK. |
| Framework plist | Passed | `plutil -lint`; Info.plist minimum is iOS 17.0. |

## Unsigned SwiftUI/Xcode build — 2026-12-30

**Command:** `bash scripts/build-ios-ipa.sh --unsigned-ipa`.

The final Xcode invocation built Release for `generic/platform=iOS`, Swift 6, with `CODE_SIGNING_ALLOWED=NO`, `CODE_SIGNING_REQUIRED=NO`, empty code-signing identity, and empty development team. It did not contact provisioning or sign the app. The first Xcode attempt failed because `ios/Frameworks` was not in the Swift framework search paths; adding `$(PROJECT_DIR)/Frameworks` resolved `import PackwrightXNative`. Details are in `FINDINGS.md`.

| Check | Result | Evidence |
| --- | --- | --- |
| Swift module import and link | Passed | `BUILD SUCCEEDED`; `nm -m` lists both C symbols as undefined external references from `PackwrightXNative`; `otool -L` lists the matching `@rpath` framework. |
| Swift concurrency | Passed | No Swift concurrency errors or warnings in the final build. |
| App architecture | Passed | Mach-O executable is arm64; `xcrun lipo -archs` reports `arm64`. |
| Embedded framework | Passed | Present under `PackwrightX.app/Frameworks/PackwrightXNative.framework`; executable is arm64 and uses Apple system dependencies. |
| Actual app Mach-O minimum | Passed | `xcrun vtool -show-build`: platform iOS, minos 17.0, SDK 27.3. App Info.plist says `MinimumOSVersion` 17.0. |
| Actual framework Mach-O minimum | Passed | `xcrun vtool -show-build`: platform iOS, minos 12.2, SDK 27.3. Framework Info.plist says 17.0; app itself requires iOS 17.0. |
| Launch/orientation metadata | Passed | Xcode project generates launch-screen metadata and lists iPhone/iPad orientations. Initial Xcode warnings disappeared. |
| Remaining Xcode warning | Informational | AppIntents metadata extraction skipped because the app has no AppIntents dependency. Warning remains visible; no unused dependency or suppression was added. |

Xcode build description signature: `a963e30b914cebfa2e39a40ea16c6894`.

## Unsigned IPA and resume

Generated archive: `.build/ios-arm64/unsigned-export/PackwrightX-unsigned.ipa`.

- `unzip -tq` passed. Archive contains `Payload/PackwrightX.app/Info.plist` and the embedded framework executable.
- The app and framework contain no `_CodeSignature` directories. This IPA must be re-signed by the chosen sideloading tool before iOS installation.
- Repeating `bash scripts/build-ios-ipa.sh --unsigned-ipa` skipped NativeAOT publish, framework packaging, Xcode app build, and IPA packaging, then rechecked architecture and Mach-O minimum versions.

| Identifier | Value |
| --- | --- |
| Native/framework fingerprint | `238d2bd5cc8e121ee249ab48079abfee99a0dc8b808aba082644a1d98e62dafd` |
| Unsigned app/IPA fingerprint | `91410b7b31d8e783e8b1cb0b51f63dfac787917c543c04ea80cb1305ae55cb67` |
| App executable SHA-256 | `c1dab6c5586fe6637d117790e4d6483b6983467b9c6dedd43a95a419bbb29999` |
| Embedded framework SHA-256 | `9416bd36b5549f634a5d352f7a24f652cb30d8878ef08fe884ce0f4152589030` |
| Unsigned IPA SHA-256 | `c0a66013c6855a13e07222e2fd818bc71ea9e30b0762440f3a3c73d8123bd1e5` |

## Phase 1 physical device metadata test — user-reported

| Check | Result | Evidence supplied by user |
| --- | --- | --- |
| Local package open and metadata parse | Passed | A 33.91 GB PRAGMATA FPKG, content ID `PPSA02530`, opened on a physical device. |
| Format version | Passed | UI/backend reported version 3. |
| Metadata completeness | Passed | 28 metadata entries returned, including filenames, sizes, and encryption flags. |
| Device/build evidence | Not supplied | Model, iOS release, app build identifier/hash, and log export are unknown. |

This report validates the prior metadata feature only. It is not evidence for the current Phase 2 source, PFS extraction, USB-C storage, cancellation, capacity checks, or memory behavior. No package data is stored in this repository.

## Phase 2 physical-device extraction — user-reported

| Check | Result | Evidence supplied by user |
| --- | --- | --- |
| Package extraction | Passed | 33.91 GB PRAGMATA FPKG (`PPSA02530`) extracted on a physical device in 200 seconds. |
| Derived throughput | 169.55 MB/s source-package-equivalent | Calculated from reported package size and duration; not measured storage write throughput. |
| Files output | Passed | Output folder created in Files with 17 top-level items. Item names and nested completeness were not supplied. |
| Diagnostics | Passed per report | No diagnostic errors recorded; diagnostic-log export succeeded. Log contents were not provided or independently inspected. |
| Build/device identity | Not supplied | Device model, iOS version, app/build ID, and tested source revision are unknown. |

At the time of this Phase 2 report, it did not demonstrate peak memory, memory bounds, cancellation, interrupted-operation recovery, USB-C/external-provider writes, capacity edge cases, full desktop extraction parity, or RecompileX import/conversion compatibility. The later user-reported RecompileX result is recorded in the Phase 3 section below.

## Phase 3 Files-mediated RecompileX integration — user-reported physical iPhone result

| Check | Result | Evidence supplied by user |
| --- | --- | --- |
| PackwrightX extraction | Passed | PRAGMATA 33.91 GB FPKG extracted in 200 seconds; `eboot.bin` and `sce_sys` were present. |
| Files-mediated handoff | Passed | RxProbe accepted the extracted folder. |
| Compiler cache | Passed per report | 830 verified cache hits and 10 misses. |
| RecompileX native conversion and IPA packaging | Passed | User reports both completed successfully. |
| Generated artifacts | Reported | `Game.dylib`: 1,190,029,160 bytes. IPA: 410,643,872 bytes. Artifact hashes and build IDs were not supplied; artifacts are not in this repository. |
| Replace existing PRAGMATA data | Passed | Existing game data was replaced with PackwrightX's extracted output. |
| Runtime | Passed for reported milestone | Startup logos, main menu, and in-game rendering were reproduced. This is not a claim of broad gameplay compatibility. |
| Device/build identity | Not supplied | Physical iPhone model, iOS version, PackwrightX source/app build, RxProbe/RecompileX versions, and exact build identifiers are unknown. |

This establishes a successful user-reported Files-mediated Phase 3 path for PRAGMATA. It does not establish desktop item-for-item extraction parity, peak memory, cancellation/recovery, external USB-C storage, or offline isolation. Airplane Mode was not reported as tested. Do not store the IPA, `Game.dylib`, package, extracted files, or user data in Git.

## Phase 2 partial build and source review — 2026-12-30

| Check | Result | Evidence |
| --- | --- | --- |
| ABI 3 NativeAOT compile | User-reported passed | The user's first Phase 2 local build at commit `669dba47e4941b07ee51b52fdb342d10b63499b1` completed NativeAOT compilation. Exact build ID/log not supplied. |
| Framework packaging | User-reported passed | Framework packaging completed in that same local build. Architecture, dependencies and exported symbols were not reported. |
| SwiftUI compile | Failed | `ContentView.swift:249:22`: `value of type 'Text' has no member 'accessibilityLiveRegion'`. |
| Frontend correction | Source change; build identity unknown | Removed the unsupported modifier. A later user-reported extraction used a working app, but the user did not identify whether it included this correction. |

Static review of remaining modifiers found no API newer than the iOS 17 deployment target: `ContentUnavailableView` is iOS 17; `NavigationStack` and `LabeledContent` are iOS 16; file import/export and remaining text/accessibility/material modifiers predate iOS 17. This is a source review, not compiler evidence.

- Source inspection confirms `Utf8JsonWriter` uses the generated `JsonTypeInfo<T>` overload over a writer capped at 64 MiB. Swift retries capacity growth, missing terminators, and decode failures at most four times.
- Source inspection confirms PFS extraction requests metadata, emits empty indexed directories, uses a package-root plus `sce_sys` layout, and validates resolved destinations with `Path.GetRelativePath`.
- Cancellation/error handling waits on a native terminal signal rather than repeatedly serializing progress. The five-minute no-progress and 24-hour maximum watchdogs are source-only; scopes remain held until worker termination.
- These code-review observations do not replace the partial user-reported build result. Static source inspection and `git diff --check` are the only validations performed in this correction session. No compiler, test runner, local launcher, CI, or device work was run here.

## Phase 2 validation still outstanding

- The earlier ABI 3 build at `669dba47e4941b07ee51b52fdb342d10b63499b1` failed in SwiftUI as recorded above. A later user-reported device extraction indicates a working app was used, but its build ID/revision and ABI 3 symbol/framework evidence are unavailable.
- The reported destination is Files, but whether it was internal storage or USB-C/external storage is unknown. RxProbe acceptance and conversion are now reported successful; item-for-item desktop extraction parity remains unchecked.
- No measured peak memory, cancellation latency, interrupted-stage cleanup/recovery, ETA accuracy, external-provider coordination, or low/unknown-capacity behavior.
- Diagnostic export succeeded per user report, but the exported log was not inspected for path/privacy content in this session.
- Offline isolation was not reported or verified. The Files-mediated flow does not establish that the whole workflow succeeds in Airplane Mode.
- `PkgPackage.ExtractTo` checks cancellation per 1 MiB transfer, reports cleanup failure, and removes only marker-owned stale stages. This is source-reviewed only, not runtime evidence. Metadata entry reads still materialize one entry at a time in memory.

The Phase 2 source baseline and user-reported local Phase 3 IPA are preserved. No Phase 3 plan review or additional build is needed for the reported successful path. For any later authorized build/device session, record exact source commit, artifact/build identifier, device/iOS version, architecture, symbols, framework dependencies, actual Mach-O minimum, diagnostics, memory and operation results.

## Historical Phase 1 checks not performed at the time

- No Apple signing, provisioning, signed IPA export, or CI.
- No automated regression suite or memory measurement. A later user-reported Phase 2 extraction is recorded above; it does not supply memory, cancellation, external-storage, or parity measurements.
- No user package or game file was used or added to Git.

The prior app/framework compile and archive checks passed. The user reports successful Phase 1 metadata parsing and a Phase 2/3 extraction-to-RecompileX runtime path. Exact build identities remain unavailable. Extraction parity, memory, cancellation/recovery, external storage, capacity, diagnostic-content, and offline-isolation checks remain open.

## Local launcher — 2026-12-30

The new launcher and fingerprint split receive static review only. Both scripts pass `bash -n`; running `~/packwrightx-build.sh --help` prints usage and exits before Git, lock, or build paths. The home symlink is executable, and all three requested artifact directories exist. `git diff --check` passes. No launcher build, fetch/fast-forward, IPA copy, signing operation, CI, or device test is initiated in this change. Therefore no new artifact, build identifier, checksum, or build log exists for this work.

| Check | Result | Evidence |
| --- | --- | --- |
| Shell syntax | Passed | `bash -n scripts/build-ios-ipa.sh` and `bash -n scripts/packwrightx-build.sh` both exited 0. |
| Launcher help | Passed | `~/packwrightx-build.sh --help` exited 0 without lock, fetch, or build setup. |
| Fingerprint split | Source-reviewed; runtime cache behavior unverified | NativeAOT input roots exclude SwiftUI source. Existing marker `238d2bd5cc8e121ee249ab48079abfee99a0dc8b808aba082644a1d98e62dafd` is from the former combined scheme, so the first user build is expected to seed the backend-only marker with one publish. |
| Artifact preservation | Source-reviewed; failure injection unrun | Build failure exits before staging/promotion; previous artifacts are only moved after a successful build and ZIP check. |
| Home installation | Passed | `~/packwrightx-build.sh` is an executable symlink to the tracked launcher; `Latest`, `Previous-Builds`, and `Logs` exist and are empty. |

## Relocated Mac checkout — 2026-12-30

| Check | Result | Evidence |
| --- | --- | --- |
| Checkout/history | Passed | `~/Developer/PackwrightX`, branch `ios-development`, commit `7a91d946f7d263d675819b6b8be9cbbb8741a399`; clean worktree and full Git history cloned locally. |
| Build caches | Passed | Copied `.build` (64M), framework (2.1M), NativeAOT `bin`/`obj` (24M/7.5M), and Pkg `bin`/`obj` (496K/800K). `diff -qr` found all six copied cache trees byte-identical; SHA-256 comparisons passed for the dylib, framework binary, IPA, and stage-marker files. |
| Launcher path | Passed | Home symlink now targets `~/Developer/PackwrightX/scripts/packwrightx-build.sh`; the symlink is readable/executable and the help path exited 0 from the relocated checkout. |
| Remote tracking | Passed | `origin` is `https://github.com/icbto09/PackwrightX.git`; a fetch of `ios-development` succeeded and the clean checkout is at `c3b5c248da47ac047ffd6ada18d3f0da25c06e41`. |
| macOS ACL inspection | Passed | The Codex workspace path had `com.apple.macl` metadata and `~/Documents` had a deny-delete ACL entry. No permissions were changed. The new `~/Developer` path had no ACL entries in `ls -le`. |
| Real build / Terminal UI | Not run | No compilation or launcher build was started. Native Terminal UI inspection was blocked by the computer-use policy, so the final check was a shell invocation from the new checkout. |
