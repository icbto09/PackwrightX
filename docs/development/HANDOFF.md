# PackwrightX development handoff

## Project identity and goal

Repository: `https://github.com/icbto09/PackwrightX`

Upstream: `https://github.com/itsmemac/Packwright`

Development branch: `ios-development`

Phase 1 baseline: `f5d7c3bd7254d04638d281331a56ea3998f55080`
Local date of this handoff: 2026-12-30.

PackwrightX adds a native SwiftUI iOS client while preserving the existing C# desktop processing engines. The target is .NET 10 NativeAOT behind a C-compatible interface, an ARM64 standalone IPA with no JIT, local processing, and a future RecompileX adapter. Never upload or commit game files. All commits must include `[skip ci]`; do not run CI or full app builds without explicit user approval.

## Current repository work

The worktree began at baseline `f5d7c3b`. A local `ios-development` branch was created from it. The initial fetch found no `origin/ios-development` branch; remote `origin/main` was the baseline. The Phase 1 source and documentation bootstrap is committed as `44df69a6bf341b5b2148500b3756d876edb2342f` (`Add PackwrightX iOS Phase 1 foundation [skip ci]`). The remote development branch is `origin/ios-development`.

### Implemented source scaffold

- `native/PackwrightX.NativeAOT/PackwrightX.NativeAOT.csproj`: `net10.0`, AOT-compatible analysis enabled, NativeAOT runtime-pack publish, shared native library, direct Pkg project reference.
- `native/PackwrightX.NativeAOT/Exports.cs`: `pwx_abi_version` and `pwx_pkg_read_metadata_json`, Cdecl exports, UTF-8 JSON buffer contract, generated JSON metadata, backend error envelopes, DTO projection. It calls `PkgPackage.Open` and disposes the package. CNT-backed packages are in scope; the existing Core FIH-only retail fallback is not yet connected.
- `ios/NativeABI/`: header, module map, and framework plist.
- `ios/PackwrightX/`: SwiftUI app, system file importer, async metadata display, C ABI client, and rotating Application Support diagnostic log. License and third-party notices are bundled for an in-app legal view.
- `ios/PackwrightX.xcodeproj/`: ARM64 iOS target and shared `PackwrightX` scheme. Deployment target is iOS 17.
- `ios/ExportOptions.plist`: development export configuration.
- `scripts/build-ios-ipa.sh`: resumable single entry point; `--native-only` stops after framework generation, full mode archives/exports IPA, `--force` reruns stages. Requires .NET 10; full mode additionally requires Apple signing setup.
- `.gitignore` excludes output framework/build results; README points to the Phase 1 doc.

## Verified audit context

- Backend projects target `net10.0`. `Packwright.Pkg` has no explicit NuGet dependency; package parsing uses streams and managed C#.
- `Packwright.Core` depends on `BCnEncoder.Net` and `SkiaSharp`, plus Containers/UFS2/Pkg. Containers depends on `ZstdSharp.Port`. First native project directly references Pkg only.
- UFS2 `DriveIO` is Windows-annotated and P/Invokes `kernel32.dll` for raw physical drive/volume access; do not expose it to iOS.
- Pkg includes memory-mapped PFS helper types. Initial package metadata path uses FileStream. Future PFS extraction still requires iOS/AOT validation.
- CRC32C checks x86 SSE4.2 and contains a managed table fallback; ARM64 behavior is not yet device-tested.
- Core contains HTTP update/title/store lookup and TCP/FTP console transfer. None is part of the local iOS metadata slice.
- Desktop `Packwright.App` is Avalonia and contains desktop shell/process/registry/storage UI. Keep this project intact.

## Toolchain and build state

Observed Mac mini toolchain: Xcode 27.3 build 27C47; iOS device/simulator SDK 27.3; Swift 6.4.4; Xcode clang/install-name tools present. .NET SDK `10.0.405` was installed using Microsoft's official installer at `/Users/nickolaswoodfy/.dotnet`; `dotnet --version` and `--list-sdks` report 10.0.405, while `file` and `xcrun lipo -archs` report the host executable as ARM64. The build script can find this user-local SDK when it is not on `PATH`. An earlier signing inventory returned zero identities; signing setup is deferred.

The original scaffold passed shell syntax, plist/project syntax, Swift frontend parse, Xcode target/scheme listing, and diff whitespace checks. Xcode listing emitted sandbox cache/simulator permission warnings but exited successfully. The build fingerprint now includes the directly referenced `src/Packwright.Pkg` tree and excludes generated directories/artifacts. Persisted diagnostic errors contain operation and error type only; detailed error strings are UI-only.

The first authorized `bash scripts/build-ios-ipa.sh --native-only` publish completed after fixing the missing `System.Runtime.InteropServices` import and all reported IL3050/IL2091 warnings without suppression. Framework packaging also passed after removing a failed `LC_RPATH` rewrite; the source dylib had no LC_RPATH and the app target supplies `@executable_path/Frameworks`. The final publish log is `.build/ios-arm64/logs/native.log`.

Verified output: SDK `10.0.405`, RID `osx-arm64`; stage fingerprint `ae98f16eb77345267b1b4bc14fed1303d5f7df7772e5628756b02f7f972e4019`; framework binary SHA-256 `58c6b8a4aaae570ab6603e7ce76fbe4614316d58c9bdb335db805069bff55d95`. `file`/`lipo` report arm64; `nm` found both declared C exports; `otool` reports the framework `@rpath` install ID and Apple system dependencies only, with no CoreCLR/hostfxr. A repeated native-only run skipped both native publish and framework packaging. No SwiftUI app build, signing, IPA, runtime package parse, device test, test suite, or CI has run. See `TESTING.md` and `FINDINGS.md` for full evidence and failed approaches.

**Ready for next build/test:** the native backend/framework stage passes. The next step is an unsigned SwiftUI/Xcode integration build after explicit authorization. Do not configure Apple signing or start IPA compilation; the user deferred both. See `STATUS.md` and `TESTING.md`.

## Immediate continuation instructions

1. Read `AGENTS.md` and all files under `docs/development/` before changing code.
2. Source/preflight commit: `04bb57a9808da083d04beccf0a3c076861d49e67` (`Prepare PackwrightX NativeAOT preflight [skip ci]`). The first NativeAOT build and framework validation have now passed; check this update's `[skip ci]` commit and push status.
3. Do not start the unsigned SwiftUI/Xcode integration build without explicit authorization. The native-only build is already complete; keep signing and IPA steps deferred.
4. After the app integration step is authorized and passes, use a user-provided local package for device validation. Never add it to Git or diagnostics.
5. Update all seven development docs alongside each meaningful change/discovery. Persistent diagnostic logs must never contain paths or exception messages.

## Design boundaries and next decisions

- Keep the C ABI narrow, fixed-width, versioned, and source-documented. Avoid passing managed/Swift object layouts across it.
- Decide whether to add header-only retail FIH fallback after measuring the AOT closure. Do not add Core as a casual project reference; that adds Core image/network/transitive graph concerns.
- Future extraction should use opaque handles, bounded streaming, explicit cancellation, pollable progress, and Swift-owned security-scoped file-provider access.
- Future RecompileX must sit behind an adapter/capability contract separate from the current Packwright engine.
- Preserve GPL-3.0, upstream notices, third-party notices, and review GPLv3 iOS User Product/install-information obligations before distribution.
