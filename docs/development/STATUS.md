# Development status

**Phase:** Phase 1 — native iOS foundation and first backend slice.

**Branch:** `ios-development` → `origin/ios-development`, based on `origin/main` at `f5d7c3bd7254d04638d281331a56ea3998f55080`.

**Readiness for next build/test:** **No.** The source scaffold is ready for its first NativeAOT publish, but the Mac has no `dotnet` executable or .NET SDK. No valid Apple code-signing identities were found, so an installable IPA is also blocked on signing setup.

## Completed

- Local `ios-development` branch established from baseline `f5d7c3bd7254d04638d281331a56ea3998f55080`.
- Backend compatibility audit completed and recorded in `FINDINGS.md`.
- SwiftUI app, C ABI NativeAOT project, real CNT-backed PKG metadata call, persistent local diagnostics, and resumable single-script IPA workflow added.
- Development documentation and repository continuation rules established.

## Active work

- First NativeAOT publish and AOT warning review are pending .NET 10 SDK availability.
- Device installation and local package parsing are pending signed IPA setup and user-provided local samples.
- Header-only retail FIH fallback and future extraction interfaces remain outstanding.

## Toolchain evidence

- Xcode 27.3 (27C47), iOS SDK 27.3, Swift 6.4.4; project scheme listing succeeded.
- `dotnet` is not found. `security find-identity -v -p codesigning` reported `0 valid identities found`.
- Static syntax/project checks passed; see `TESTING.md`. No application build, publish, test suite, or CI was run.

## Next steps

1. Install and verify the .NET 10 SDK on the Mac mini.
2. Run the approved native-only first publish with `scripts/build-ios-ipa.sh --native-only`; resolve every warning/error without suppression.
3. Configure an Apple Developer team, unique bundle ID, and signing identity/profile; then obtain explicit approval before full IPA build/export.
4. Install on ARM64 iOS hardware and parse a local CNT-backed package; record device/build identifiers and diagnostic evidence.
5. Continue with retail fallback and extraction/storage/cancel/progress design after the initial AOT slice is proven.
