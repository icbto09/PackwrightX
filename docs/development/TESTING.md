# Testing and build record

## Current result

**NativeAOT-only publish and framework packaging passed.** No AOT warnings/errors remain. ARM64, the declared C ABI symbols, load ID, dependencies, framework plist, and resumable stage behavior were verified. The SwiftUI app has not been built or run. Apple signing, IPA compilation/export, device testing, and CI have not been performed.

## Toolchain — 2026-12-30

| Check | Result | Evidence |
| --- | --- | --- |
| .NET SDK | Passed | `10.0.405`, installed at `/Users/nickolaswoodfy/.dotnet`. |
| `dotnet --info` | Passed | RID `osx-arm64`; SDK base path `/Users/nickolaswoodfy/.dotnet/sdk/10.0.405/`; host runtime `10.0.16`, architecture `arm64`. |
| `file` / `xcrun lipo -archs` on dotnet | Passed | Mach-O 64-bit arm64; output `arm64`. |
| Xcode | Previously verified | Xcode 27.3 build 27C47; iOS SDK 27.3; Swift 6.4.4. |

## NativeAOT build — 2026-12-30

**Command:** `bash scripts/build-ios-ipa.sh --native-only`.

The first invocation failed before compilation because .NET could not write its first-use sentinel under the installed SDK directory within the sandbox. Retrying the same authorized command with the required filesystem access progressed to publish. The first publish exposed a missing `System.Runtime.InteropServices` import and IL3050 warnings in generic memory mapping helpers. After switching to generic `Marshal` overloads, the next publish exposed IL2091 for unannotated generic type requirements. Those signatures now carry `DynamicallyAccessedMembers` annotations. The framework stage then found that the `install_name_tool -rpath` command targeted a nonexistent `LC_RPATH`; the dylib has no such load command and the Xcode app target already provides `@executable_path/Frameworks`. Removing that invalid rewrite while retaining the framework install ID correction resolved packaging. Full attempt details and root causes are in `FINDINGS.md`.

Final native publish log: `.build/ios-arm64/logs/native.log`. The final publish completed with no warnings or errors. Restore reported both projects up-to-date.

| Check | Result | Evidence |
| --- | --- | --- |
| `file ios/Frameworks/PackwrightXNative.framework/PackwrightXNative` | Passed | Mach-O 64-bit dynamically linked shared library, arm64. |
| `xcrun lipo -archs .../PackwrightXNative` | Passed | `arm64`; `xcrun lipo -verify_arch arm64` passed. |
| `nm -gU .../PackwrightXNative` | Passed | `_pwx_abi_version` and `_pwx_pkg_read_metadata_json`. |
| `otool -D .../PackwrightXNative` | Passed | `@rpath/PackwrightXNative.framework/PackwrightXNative`. |
| `otool -L .../PackwrightXNative` + iOS SDK presence check | Passed | Apple system libraries/frameworks only: libc++, libSystem, libobjc, Swift Core/Foundation, zlib, ICU, CoreFoundation, CryptoKit, Foundation, Network, Security, GSS. Every listed dependency was found in the iOS 27.3 SDK. No `libcoreclr` or `libhostfxr`. |
| `plutil -lint` on generated framework `Info.plist` | Passed | Framework metadata parses; minimum OS is 17.0. |
| Resumable native-only rerun | Passed | Printed “Skipping NativeAOT publish” and “Skipping framework packaging”; no compilation was performed on this repeat. |

Build/stage fingerprint: `ae98f16eb77345267b1b4bc14fed1303d5f7df7772e5628756b02f7f972e4019`.

Framework executable SHA-256: `58c6b8a4aaae570ab6603e7ce76fbe4614316d58c9bdb335db805069bff55d95`.

## Static checks and earlier evidence

| Check | Result | Evidence/limit |
| --- | --- | --- |
| `bash -n scripts/build-ios-ipa.sh` | Passed | Shell syntax only. |
| Fingerprint file-list check | Passed | 67 inputs; includes `src/Packwright.Pkg/Reader/PkgPackage.cs`; no generated directories or binary outputs. |
| Diagnostic call-site review | Passed | Persistent failures contain operation and error type only; localized messages are UI-only. |
| `git diff --check` | Passed | Current source and documentation diff has no whitespace errors. |
| `plutil -lint` on source plist/Xcode project | Previously passed | Initial scaffold. |
| `swiftc -frontend -parse ...` | Previously passed | Initial scaffold syntax only; not rerun here. |
| `xcodebuild -list` | Previously passed | Target/scheme discovery only; not an app build. |

## Not performed and next stage

- No Xcode app build/link, archive, signing, IPA export, simulator/device run, package metadata runtime call, automated test suite, or CI has run.
- The next integration check is an unsigned Xcode app target build to verify Swift import/link. Run only after explicit authorization. Do not configure signing or build/export a full IPA yet.
- Later device tests should use a user-provided local package. Record device/app IDs, result, memory, and path-free diagnostics. Do not commit packages or sensitive data.

No runtime, memory, regression, or device observations exist yet. A clean NativeAOT publish establishes compile compatibility for this initial project reference closure, not end-to-end application behavior.
