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

The original scaffold passed static-only checks: shell syntax, plist/project syntax, Swift frontend parse, Xcode target/scheme listing, and diff whitespace check. Xcode listing emitted sandbox cache/simulator permission warnings but exited successfully. This follow-up corrects the build fingerprint to include `src/Packwright.Pkg` plus bridge/UI/ABI/Xcode/license inputs and to omit generated directories and artifacts. It also removes raw localized error messages from persisted diagnostics; only operation label and error type are logged. Current follow-up static checks are listed in `TESTING.md`. No .NET restore/compile/publish, Xcode build/archive, IPA export, automated test, simulator/device test, or CI has run. Treat NativeAOT compatibility and app behavior as unverified.

**Ready for next build/test:** prepared for a first NativeAOT-only build after explicit user authorization. NativeAOT compatibility is unverified. Do not configure Apple signing or run full IPA compilation until the backend validates. See `STATUS.md` and `TESTING.md` for current state.

## Immediate continuation instructions

1. Read `AGENTS.md` and all files under `docs/development/` before changing code.
2. Source and audit update commit: `04bb57a9808da083d04beccf0a3c076861d49e67` (`Prepare PackwrightX NativeAOT preflight [skip ci]`). Confirm this commit and its documentation follow-up are pushed to `ios-development`.
3. Do not build until the user explicitly approves. Then start with `scripts/build-ios-ipa.sh --native-only` and preserve all AOT warnings/logs. Do not suppress warnings.
4. Only after the native stage validates, configure signing and get approval for full archive/export. Use a user-provided local package for device validation. Never add it to Git or diagnostics.
5. Update all seven development docs alongside each meaningful change/discovery. Persistent diagnostic logs must never contain paths or exception messages.

## Design boundaries and next decisions

- Keep the C ABI narrow, fixed-width, versioned, and source-documented. Avoid passing managed/Swift object layouts across it.
- Decide whether to add header-only retail FIH fallback after measuring the AOT closure. Do not add Core as a casual project reference; that adds Core image/network/transitive graph concerns.
- Future extraction should use opaque handles, bounded streaming, explicit cancellation, pollable progress, and Swift-owned security-scoped file-provider access.
- Future RecompileX must sit behind an adapter/capability contract separate from the current Packwright engine.
- Preserve GPL-3.0, upstream notices, third-party notices, and review GPLv3 iOS User Product/install-information obligations before distribution.
