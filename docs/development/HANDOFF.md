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
- `scripts/build-ios-ipa.sh`: resumable single entry point; `--native-only` stops after framework generation, `--unsigned-app-only` builds/links without signing, `--unsigned-ipa` packages an unsigned IPA, and default full mode archives/exports a signed development IPA. Requires .NET 10; signed full mode additionally requires Apple signing setup.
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

The original scaffold passed shell syntax, plist/project syntax, Swift frontend parse, Xcode target/scheme listing, and diff whitespace checks. The build fingerprint includes the directly referenced `src/Packwright.Pkg` source and excludes generated outputs. Persisted diagnostic errors contain operation and error type only.

The first NativeAOT publish/framework build passed with no unresolved AOT diagnostics. See `FINDINGS.md` for the compile fixes. The first Xcode build could not find the framework module because `ios/Frameworks` was absent from the target's Swift framework search paths. Adding `$(PROJECT_DIR)/Frameworks` to both app configurations fixed the import/link. Launch-screen and iPhone/iPad orientation settings were also added. The final Release Swift 6 build succeeded without Swift concurrency diagnostics. One informational AppIntents metadata warning remains because no AppIntents framework is used; it was not suppressed.

`bash scripts/build-ios-ipa.sh --unsigned-ipa` built the arm64 app with code signing disabled and produced `.build/ios-arm64/unsigned-export/PackwrightX-unsigned.ipa`. The app imports and links `_pwx_abi_version` and `_pwx_pkg_read_metadata_json`; its Mach-O minos is iOS 17.0. The embedded NativeAOT framework is arm64 with Mach-O minos 12.2. The IPA has no code signature and requires later sideload re-signing before installation. A repeat run skipped NativeAOT publish, framework packaging, Xcode app build, and IPA packaging. No iPhone install or runtime package parse has run.

Build identifiers and artifact hashes, including Xcode build description signature `a963e30b914cebfa2e39a40ea16c6894`, are in `TESTING.md`. No Apple signing setup, provisioning, signed IPA export, or CI was performed.

**Readiness:** the app/framework link and unsigned packaging are validated. The first functional iPhone test is conditional on an authorized sideloading tool re-signing the IPA; do not configure signing or start the signed IPA workflow until explicitly authorized. See `STATUS.md` and `TESTING.md`.

## Local build launcher and artifacts

The tracked launcher is `scripts/packwrightx-build.sh`, installed on the Mac mini as `~/packwrightx-build.sh`. Its target is the user-facing build checkout at `~/Developer/PackwrightX`, outside the protected Codex workspace. That clone was created at commit `7a91d946f7d263d675819b6b8be9cbbb8741a399`, with full Git history and copies of `.build`, the generated framework, and NativeAOT/Pkg `bin` and `obj` caches. Its `origin` is `https://github.com/icbto09/PackwrightX.git`; the explicit fetch/fast-forward performed during relocation reached `c3b5c248da47ac047ffd6ada18d3f0da25c06e41`. The one-line user command is `~/packwrightx-build.sh`. It resolves the symlink back to the checkout, takes a per-user atomic lock, requires branch `ios-development` and a clean tracked/untracked worktree, fetches `origin/ios-development`, rejects local-ahead or divergent commits, and runs `git merge --ff-only`. It then re-executes the latest tracked launcher and invokes `bash scripts/build-ios-ipa.sh --unsigned-ipa`. No reset, rebase, stash, signing configuration, CI, or build occurs during installation.

Successful artifacts live outside Git in `~/PackwrightX-Artifacts/Latest`, `Previous-Builds`, and `Logs`. Build output remains visible in Terminal and is also logged. After a successful build and ZIP validation, the launcher stages an unsigned IPA named with the full commit hash, UTC timestamp, and process suffix, creates and verifies a SHA-256 sidecar, and writes a text provenance record with branch, commit, timestamp, command, architecture status, tool versions, and stage fingerprints. It promotes this artifact set to `Latest`, preserving the former successful set in `Previous-Builds`, then asks Finder to open `Latest`. A failed build does not rotate artifacts. The launcher does not upload or commit artifacts.

The build script now separates `BACKEND_FINGERPRINT` (NativeAOT + referenced Pkg source/config + shared .NET settings + script + toolchain), `FRAMEWORK_FINGERPRINT` (backend + NativeABI), and `FRONTEND_FINGERPRINT` (framework + SwiftUI/Xcode/export/legal resources). SwiftUI-only changes are outside the backend hash. The source-reviewed behavior has not yet been exercised through a launcher build; no build was initiated as part of this work. Inspect `FINDINGS.md` and the latest section of `CHANGELOG.md` for validation limits and commit linkage.

The current generated native/framework marker is the old combined value `238d2bd5cc8e121ee249ab48079abfee99a0dc8b808aba082644a1d98e62dafd`. It does not establish the new backend-only cache key, so expect one NativeAOT publish on the first user-started launcher run. This is the planned cache migration; it has not been run.

## Immediate continuation instructions

1. Read `AGENTS.md` and all files under `docs/development/` before changing code.
2. Confirm launcher commit `f369a528c8e63aa95380d020f86cf1c789890fa5` and its later documentation commits are pushed to `ios-development`; then let the `~/Developer/PackwrightX` checkout fast-forward on the user's next launcher run.
3. Do not invoke `~/packwrightx-build.sh` while performing static work; its normal path compiles. The user requested that they start the first launcher build themselves.
4. The existing unsigned SwiftUI/Xcode integration build and unsigned IPA packaging passed. Select a sideload/re-signing route before the first iPhone test; do not store credentials/profiles in Git.
5. Use a user-provided local package for device validation. Never add it to Git or diagnostics.
6. Update all seven development docs alongside each meaningful change/discovery. Persistent app diagnostics must never contain paths or exception messages.

## Design boundaries and next decisions

- Keep the C ABI narrow, fixed-width, versioned, and source-documented. Avoid passing managed/Swift object layouts across it.
- Decide whether to add header-only retail FIH fallback after measuring the AOT closure. Do not add Core as a casual project reference; that adds Core image/network/transitive graph concerns.
- Future extraction should use opaque handles, bounded streaming, explicit cancellation, pollable progress, and Swift-owned security-scoped file-provider access.
- Future RecompileX must sit behind an adapter/capability contract separate from the current Packwright engine.
- Preserve GPL-3.0, upstream notices, third-party notices, and review GPLv3 iOS User Product/install-information obligations before distribution.
