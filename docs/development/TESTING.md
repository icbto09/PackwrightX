# Testing and build record

## Current result

**No application build or functional test has run.** The project is not ready for its first NativeAOT build because no .NET SDK is installed. No valid code-signing identity is available for IPA export.

## Static checks — 2026-12-30

| Check | Result | Evidence/limit |
| --- | --- | --- |
| `bash -n scripts/build-ios-ipa.sh` | Passed | Shell syntax only; script was not executed. |
| `plutil -lint ios/NativeABI/Info.plist ios/ExportOptions.plist ios/PackwrightX.xcodeproj/project.pbxproj` | Passed | The three property-list/project files parsed. |
| `swiftc -frontend -parse ios/PackwrightX/PackwrightXApp.swift ios/PackwrightX/ContentView.swift ios/PackwrightX/BackendClient.swift ios/PackwrightX/DiagnosticLog.swift` | Passed | Swift syntax parse only. No module/type check or app build. |
| `xcodebuild -list -project ios/PackwrightX.xcodeproj` | Passed | Xcode listed target and shared scheme `PackwrightX`. Cache and simulator-service warnings appeared under sandbox restrictions; no build action was requested. |
| `git diff --check` | Passed | No whitespace errors in tracked diff at that point. |
| `dotnet --info` / `dotnet --version` | Blocked | `zsh: command not found: dotnet`. No C# compilation or AOT analysis. |
| Signing inventory | Blocked | `security find-identity -v -p codesigning`: `0 valid identities found`. |

No test suite, CI, NativeAOT publish, Xcode build/archive, IPA export, simulator run, or device run was performed. No game package was supplied or included.

## Required first validation sequence

1. Verify an installed .NET 10 SDK and Xcode/iOS SDK on the Mac mini.
2. With explicit approval, run `scripts/build-ios-ipa.sh --native-only`. Retain all NativeAOT/trimming warnings and resolve them; do not suppress warnings to obtain a binary.
3. Inspect the produced framework for `arm64`, exported C symbols, and expected load commands. Preserve publish logs and tool versions.
4. After Apple signing setup and explicit approval, run the full single-script archive/export workflow.
5. Install the ARM64 IPA on an iOS device. Record device model, iOS version, app build, test file class (without storing/uploading user package data), observed metadata, memory behavior, and diagnostics.
6. Test error cases, large metadata entry tables, security-scoped provider URLs, repeated parses/handle disposal, and app foreground/background behavior.

## Memory and regression record

No memory measurements, regression runs, or runtime observations exist yet. Do not infer performance or compatibility from syntax checks or project listing.
