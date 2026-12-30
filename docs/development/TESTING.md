# Testing and build record

## Current result

**No compilation or functional test has run.** The Mac has the verified .NET 10 ARM64 SDK, so the NativeAOT-only stage is prepared and awaits explicit authorization. The backend remains unvalidated. Apple signing and full IPA compilation are deferred until that backend passes NativeAOT validation.

## Toolchain verification — 2026-12-30

| Check | Result | Evidence/limit |
| --- | --- | --- |
| `/Users/nickolaswoodfy/.dotnet/dotnet --version` | Passed | `10.0.405`. SDK query only. |
| `/Users/nickolaswoodfy/.dotnet/dotnet --list-sdks` | Passed | `10.0.405 [/Users/nickolaswoodfy/.dotnet/sdk]`. |
| `/Users/nickolaswoodfy/.dotnet/dotnet --info` | Passed | RID `osx-arm64`, SDK base path `/Users/nickolaswoodfy/.dotnet/sdk/10.0.405/`, host runtime `10.0.16`, architecture `arm64`. |
| `file /Users/nickolaswoodfy/.dotnet/dotnet` | Passed | Mach-O 64-bit executable, arm64. |
| `xcrun lipo -archs /Users/nickolaswoodfy/.dotnet/dotnet` | Passed | `arm64`. |
| .NET SDK download/install | Passed | Official Microsoft install script, SDK `10.0.405`, architecture `arm64`; install root `/Users/nickolaswoodfy/.dotnet`. |

The installer and SDK verification did not run restore, compilation, NativeAOT publish, Xcode build, or tests. Xcode evidence from the initial audit remains Xcode 27.3 (27C47), iOS SDK 27.3, Swift 6.4.4. A prior signing inventory reported zero valid identities; signing setup is deferred.

## Static checks — 2026-12-30

| Check | Result | Evidence/limit |
| --- | --- | --- |
| `bash -n scripts/build-ios-ipa.sh` | Passed | Shell syntax only; does not invoke build stages. |
| Fingerprint file-list check | Passed | The exact `find` input expression selected 67 files, included `src/Packwright.Pkg/Reader/PkgPackage.cs`, and matched no generated directories or binary artifacts. No build-stage function was invoked. |
| Diagnostic call-site review | Passed | Failure log writes contain operation labels and error types only. `localizedDescription` remains only in UI error assignments; the selected URL path is passed to the backend but not to the diagnostic logger. |
| `git diff --check` | Passed | Whitespace validation only. |
| `plutil -lint ...` | Previously passed | Initial scaffold plist/Xcode syntax; files were not changed in this update. |
| `swiftc -frontend -parse ...` | Previously passed | Initial scaffold syntax only. Not rerun in this update to keep tool use away from compiler commands. |
| `xcodebuild -list -project ...` | Previously passed | Target/scheme listing only; initial sandbox warnings noted in `FINDINGS.md`. |

No `dotnet restore`, `dotnet build`, `dotnet publish`, Xcode build/archive, IPA export, CI, simulator/device run, or test suite was invoked. No package samples, game files, credentials, provisioning data, or private diagnostic output were added.

## First NativeAOT-only validation sequence

1. Get explicit user authorization before running `scripts/build-ios-ipa.sh --native-only` (this invokes `dotnet publish`).
2. Save the complete NativeAOT output under the ignored `.build/ios-arm64/logs/` area and report SDK/runtime pack details plus every warning/error. Resolve compatibility findings without suppressions.
3. Inspect the resulting framework architecture, exported C symbols, and load commands. Record exact artifact identifiers and validation results.
4. Do not configure signing or start the full IPA workflow until the backend validates. After that point, signing and IPA work still require explicit authorization.
5. Device testing should use a user-provided local package. Record device/iOS/app identifiers, outcome, memory observations, and path-free diagnostics; never copy the package into the repository.

## Memory and regression record

No runtime, memory, regression, or device observations exist yet. Do not infer NativeAOT compatibility, parser correctness, or performance from source inspection, SDK presence, or shell checks.
