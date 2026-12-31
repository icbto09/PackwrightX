# PackwrightX iOS Phase 1

**Status:** Phase 1 metadata and historical NativeAOT/unsigned app checks passed. The user reports successful Files-mediated Phase 3 integration on a physical iPhone: PRAGMATA extraction in 200 seconds, `eboot.bin` and `sce_sys` accepted by RxProbe, 830 verified compiler-cache hits and 10 misses, successful native conversion and IPA packaging, game-data replacement, and reproduction of startup logos, main menu, and in-game rendering. Preserve the current source baseline and reported local IPA. Extraction parity, memory, cancellation/recovery, external storage, and offline isolation remain untested. No build or CI was initiated for this documentation update.

**Branch and baseline:** `ios-development`, based on `f5d7c3bd7254d04638d281331a56ea3998f55080`.

**Attribution:** PackwrightX is based on [itsmemac/Packwright](https://github.com/itsmemac/Packwright). Keep the upstream copyright notices, `LICENSE`, and `THIRD_PARTY_NOTICES.md` with all derived work.

## Architecture

The iOS app is a native SwiftUI target in `ios/PackwrightX.xcodeproj`. It does not host Avalonia or a managed .NET runtime. The `native/PackwrightX.NativeAOT` class library targets `net10.0`, enables NativeAOT, and exports C calling-convention functions marked with `UnmanagedCallersOnly`. The build packages the resulting ARM64 shared library in an iOS framework with a hand-written C header and module map. Swift imports that module and exchanges UTF-8 JSON through fixed-width C buffers.

The initial backend operation calls the existing `Packwright.Pkg.Reader.PkgPackage.Open` parser and returns a small JSON projection of real PKG metadata. It disposes the package handle after projection. The first boundary supports CNT-backed packages; the header-only FIH fallback for retail packages without embedded CNT metadata is not wired in yet. The bridge reports parser exceptions as an explicit error response; it does not invent metadata or suppress NativeAOT analysis warnings.

The NativeAOT project references `Packwright.Pkg` directly. It does not reference the desktop app, Core, Containers, or UFS2 in this first slice, which keeps the AOT dependency graph focused on the existing package engine.

The app presents the system file importer, holds the selected URL's security-scoped access while parsing, and displays the package kind, content ID, size, and metadata entries. Package bytes stay on device. The persistent log is stored under the app's Application Support directory; it records operation events and error types, never package contents, selected paths, URLs, or localized exception messages. Detailed error text may be shown in the app UI.

The NativeAOT library is a shared library because .NET's native library guidance documents shared libraries as the supported NativeAOT library mode and packages the iOS `.dylib` in a framework for Xcode. It is not a static library. [Microsoft's iOS-like framework guide](https://learn.microsoft.com/en-us/dotnet/core/deploying/native-aot/ios-like-platforms/creating-and-consuming-custom-frameworks) documents this framework packaging path, and [the NativeAOT library overview](https://learn.microsoft.com/en-us/dotnet/core/deploying/native-aot/libraries) says only shared libraries are officially supported.

## Backend audit

The audit covered `src/Packwright.Core`, `src/Packwright.Pkg`, `src/Packwright.Containers`, and `src/Packwright.Ufs2`, including their project references and the desktop app boundary.

| Area | Finding | iOS treatment |
| --- | --- | --- |
| Package metadata | `Ps5PkgReader` and `PkgPackage` parse PKG headers, CNT entries, and segments using managed stream and binary-reading code. | The bridge calls `PkgPackage.Open` as-is for CNT-backed packages. Header-only retail FIH fallback remains outstanding. |
| Package and crypto engines | `Packwright.Pkg` is a .NET 10 class library with unsafe code, managed crypto, stream parsing, and PFS helpers. It has no explicit NuGet dependency. | Keep the existing engine. The prior ABI 1 `ios-arm64` publish completed without warnings after AOT-safe generic marshalling annotations. The user reports the ABI 1 metadata feature passed on a physical device; ABI 3 NativeAOT compilation and framework packaging are also user-reported as passed, while SwiftUI integration failed. |
| Containers and UFS2 | `Packwright.Containers` uses `ZstdSharp.Port`; `Packwright.Core` references it and UFS2. `DriveIO` is explicitly Windows-only and P/Invokes `kernel32.dll` for raw device I/O. | Do not expose raw-device operations in the iOS app. Keep the existing desktop implementation intact. |
| Core optional libraries | `Packwright.Core` references `BCnEncoder.Net` and `SkiaSharp` for image work. Core also contains network and console-transfer services. | The native boundary calls the package parser only. AOT output must confirm unused image/network code and native assets are trimmed cleanly. No remote lookup or transfer is part of the iOS flow. |
| Intrinsics | CRC-32C checks `Sse42.X64.IsSupported` and has a table-based fallback. | ARM64 should take the managed fallback; confirm through ARM64 publish and a device package parse. |
| Memory mapping | `Packwright.Pkg` includes wrappers around `MemoryMappedViewAccessor` for PFS helpers. The package metadata path used here reads through `FileStream`; the audit found no `MemoryMappedFile.CreateFromFile` call in the backend source. | No memory-mapped access is used by the first operation. Validate any later inner-image path against iOS and NativeAOT before enabling it. |
| Desktop UI and APIs | `Packwright.App` is an Avalonia desktop executable (`WinExe`, `Avalonia.Desktop`) and contains desktop window, shell/process, registry, and desktop storage-provider code. | The iOS target has separate SwiftUI files and does not reference `Packwright.App`. |
| Dynamic loading and reflection | No explicit assembly loading or `Reflection.Emit` use was found in the audited backend directories. | The focused bridge JSON serialization uses a source-generated `JsonSerializerContext`. If Core services are added to the iOS closure later, analyze their serializer and reflection paths then. Keep all publish warnings visible. |
| System.Drawing | No `System.Drawing` use was found in the audited backend directories. | No action for the metadata slice. |

The source audit alone was not proof of NativeAOT compatibility. The first real `dotnet publish` for the initial ABI 1 Pkg reference closure completed without unresolved trimming/AOT warnings. No warnings were disabled. The historical ABI 1 publish and metadata device test did not establish ABI 3 compatibility or Phase 2 extraction behavior; the later ABI 3 and extraction reports are recorded below.

## Build and toolchain

The single entry point supports a first NativeAOT-only pass without signing credentials and a full package pass:

```sh
./scripts/build-ios-ipa.sh --native-only
DEVELOPMENT_TEAM=YOURTEAMID BUNDLE_ID=your.unique.bundle.id ./scripts/build-ios-ipa.sh
```

The script resumes completed stages when their source/toolchain fingerprint matches. NativeAOT, framework, and frontend fingerprints are independent, so SwiftUI-only changes do not invalidate NativeAOT. Backend fingerprint inputs include the complete non-generated source/configuration tree of the directly referenced `src/Packwright.Pkg` project, the NativeAOT bridge, shared build files, build script, and toolchain. The framework fingerprint adds the C ABI files; frontend inputs add SwiftUI, Xcode project, export settings, and bundled license files. `bin`, `obj`, `.build`, DerivedData, workspaces/user data, archives, apps, frameworks, dSYMs, and generated binaries are pruned. The script finds a user-local .NET install under `$DOTNET_ROOT` or `$HOME/.dotnet` when `dotnet` is not already on `PATH`. `--native-only` publishes `ios-arm64`, packages the shared library and C module as `PackwrightXNative.framework`, and checks the framework architecture. `--unsigned-app-only` builds/links the SwiftUI target without signing; `--unsigned-ipa` additionally packages `Payload/PackwrightX.app` as an unsigned IPA for a later sideloading re-signing tool. Neither mode configures provisioning or signing. The default full invocation archives the SwiftUI app and exports a signed development IPA. Per-stage output is kept under `.build/ios-arm64/logs/`. `--force` reruns all stages. Build outputs and the generated framework are ignored by Git.

For ordinary local iOS builds, run `~/packwrightx-build.sh`. The Mac mini build checkout is `~/Developer/PackwrightX`, outside the protected Codex workspace. The launcher requires a clean `ios-development` checkout, fetches and fast-forwards only, then reuses `--unsigned-ipa`. Successful IPA files, SHA-256 checksums, provenance, and logs stay in `~/PackwrightX-Artifacts/{Latest,Previous-Builds,Logs}`. It does not configure signing. Do not run this launcher for static validation; it starts the build.

Toolchain observed on the Mac mini on 2026-12-30:

- Xcode 27.3 (build 27C47), selected at `/Applications/Xcode.app/Contents/Developer`.
- iOS device and simulator SDK 27.3.
- Apple Swift 6.4.4, target `arm64-apple-macosx27.0.0`.
- Xcode `clang` and `install_name_tool` available.
- .NET SDK `10.0.405` is installed at `/Users/nickolaswoodfy/.dotnet`. `dotnet --version` and `--list-sdks` report `10.0.405`; `file` and `xcrun lipo -archs` identify its host executable as ARM64.
- `security find-identity -v -p codesigning` reports zero valid code-signing identities.

The prior ABI 1 NativeAOT-only stage and unsigned SwiftUI/Xcode app build passed. Framework binary SHA-256 is recorded in `TESTING.md`. The prior app Mach-O is arm64 with minimum iOS 17.0; its embedded framework Mach-O is arm64 with minimum iOS 12.2. `nm`/`otool` confirmed Swift references to the ABI 1 exports and embedded `@rpath` dependency. The unsigned IPA has no `_CodeSignature` directory and requires a sideloading tool to re-sign before iOS installation. No signing identity or provisioning profile was configured.

The `--unsigned-ipa` script was rerun and skipped native publish, framework packaging, Xcode app build, and IPA packaging, confirming prior resume behavior for the historical ABI 1 build. No signed archive/export or CI job was run. One visible nonfatal Xcode warning remained because AppIntents metadata extraction was skipped for an app without an AppIntents dependency; no diagnostic suppression was added.

## Phase 2 stable implementation and device report (ABI 3)

The ABI 3 bridge exposes PFS file/directory inspection, extraction start/progress/cancel/release, and a terminal wait. It calls the existing `PkgPackage` reader and `ExtractTo`; no second parser or desktop-engine rewrite was added. JSON uses the source-generated `JsonTypeInfo<T>` overload with `Utf8JsonWriter` and a capped 64 MiB buffer. Swift handles response growth, missing terminators, and decode failures with at most four attempts. Progress JSON polling has a five-minute no-change watchdog and 24-hour total limit. On cancellation/error, a native completion signal replaces repeated JSON polling; Files access remains held through native termination.

The user reports that ABI 3 NativeAOT compilation and framework packaging completed at `669dba47e4941b07ee51b52fdb342d10b63499b1`. SwiftUI compilation then failed at `ContentView.swift:249:22` with `value of type 'Text' has no member 'accessibilityLiveRegion'`; that modifier was removed in `a9a255efe88a5688e0d2f4a44151d100616c2535`. The user later reported a successful physical-device extraction, so a working app was used, but the tested build ID/source revision was not supplied. The earlier source review found the remaining modifiers align with the iOS 17 deployment target; that review alone was not compiler evidence.

Extraction sets `includeMetadata: true`, matching the desktop `Ps5PackageExtraction` call, recreates indexed empty directories, writes real metadata entries beneath `sce_sys`, and puts the PFS title root directly inside the content-ID-named output folder. The user reports that PRAGMATA's 33.91 GB extraction took 200 seconds and produced 17 top-level items in Files, with no recorded diagnostic errors and successful diagnostic export. RxProbe accepted the extracted folder and the user confirms `eboot.bin` and `sce_sys` were present. The reported 169.55 MB/s is derived source-package-equivalent throughput, not direct storage-write measurement. RxProbe acceptance establishes this folder's usability for the reported title, but the item list was not supplied and exact desktop parity across all entries/packages remains unverified. Payload transfer uses a 1 MiB buffer; existing metadata-entry reads still materialize one entry in memory.

The final destination must not exist. A per-destination exclusive lock protects staging recovery and extraction. Fresh stages have GUID-bound markers; recovery removes only marker-owned, valid matching stage folders. Every path uses canonical relative containment checks. Current-stage cleanup failures remain visible. Unmarked crash orphans are deliberately retained rather than deleted speculatively. These safeguards are source-reviewed only.

The app displays every metadata entry, allows file and destination-folder selection through Files, checks PFS plus metadata capacity with a 5%/128 MiB reserve, and exposes progress, smoothed transfer speed, ETA, cancellation and diagnostic-log export. Security scopes and `NSFileCoordinator` remain active while the worker runs. USB-C media is available through Files when iOS exposes it, but external-provider behavior is not device-tested. If an underlying native file operation never returns, terminal waiting can continue so the app does not revoke access early.

PFS index, DTO and decoded UI memory scale with file count; each metadata entry may also be materialized temporarily. JSON response size is capped at 64 MiB, but total process memory is not constant. No paging or peak-memory measurement exists. The ABI 3 NativeAOT/framework stages are user-reported as compiled; a later extraction report indicates a working app was used, but its source revision and binary identity are unknown.

## Phase 3 Files-mediated RecompileX integration (successful user-reported device run)

Keep the current ABI versioned and avoid passing managed objects or Swift structs across it. The JSON response is suitable for initial metadata display and diagnostic capture.

The user reports that RxProbe accepted PackwrightX's Files-extracted PRAGMATA folder with `eboot.bin` and `sce_sys`; RecompileX completed native conversion and IPA packaging. The user reported 830 verified compiler-cache hits and 10 misses, `Game.dylib` at 1,190,029,160 bytes, and IPA at 410,643,872 bytes. Replacing existing PRAGMATA game data with PackwrightX's extraction reproduced startup logos, the main menu, and in-game rendering. This confirms Files-mediated handoff for this title and workflow. No PackwrightX API, shared-container access, RecompileX dependency, direct launch mechanism, or integration code was added. Device model, iOS version, source/build IDs and artifact hashes were not supplied; artifacts remain local. Airplane Mode/offline-isolation behavior was not tested.

## Licensing and handling

The repository's GPL-3.0 license and existing third-party notices continue to apply. Preserve source attribution and provide the required corresponding source with any distributed binary. Before distributing an IPA beyond local development, review GPLv3's User Product and installation-information requirements for the intended distribution method. Never add sample game files, test packages, or user-selected package paths to Git, logs, or build artifacts.

## Remaining work

1. Select an authorized sideloading tool and re-sign the unsigned IPA outside the repository; no signing credentials belong in Git.
2. The user reports one successful Phase 2 extraction and Phase 3 RecompileX conversion/runtime path. Record device/build identifiers if available; do not infer them.
3. Only when separately authorized, configure Apple signing and run the signed IPA workflow.
4. Decide whether to connect the Core reader's header-only retail fallback after evaluating its additional AOT closure.
5. Measure peak memory, cancellation cleanup, interrupted-operation recovery, USB-C/provider-capacity cases, and item-level desktop parity. Inspect exported diagnostics and separately verify offline isolation. Preserve the successful Files-mediated RecompileX baseline.
