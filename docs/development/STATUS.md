# Development status

**Phase:** Phase 1 — native iOS foundation and package metadata.

**Branch:** `ios-development`, based on `f5d7c3bd7254d04638d281331a56ea3998f55080`.

**Latest source update:** `073512ada1298eaddf79cb71f4e1ef67a89c20e4` (`Validate PackwrightX NativeAOT framework [skip ci]`).

**Readiness:** **NativeAOT-only build is validated.** The generated framework is ARM64, exports both declared C ABI functions, and uses the expected `@rpath` install ID. A repeat run resumed by skipping publish and framework packaging. **Ready for the next stage: SwiftUI/Xcode integration validation after explicit authorization.** No app build, signing setup, IPA build, or device test has run.

## Completed

- .NET SDK `10.0.405` is installed at `/Users/nickolaswoodfy/.dotnet` and verified as `osx-arm64`.
- `bash scripts/build-ios-ipa.sh --native-only` completed with no remaining warnings or errors.
- Fixed the C ABI namespace compile error, replaced reflection-based `Marshal` overloads, and added linker annotations required for generic marshalling.
- Corrected framework packaging by removing an invalid `LC_RPATH` rewrite; the Xcode app target already supplies `@executable_path/Frameworks`.
- Verified ARM64, C exports, system-only dynamic dependencies, framework metadata, and resumable stage markers. Details are in `TESTING.md`.

## Active work and limits

- SwiftUI app linking and runtime metadata parsing remain unverified. Next step is an explicitly authorized unsigned Xcode integration build; do not configure Apple signing or run the IPA workflow yet.
- Full IPA, device parsing, retail FIH fallback, extraction, cancellation, progress, storage-provider integration, and RecompileX remain outstanding.
- No CI was run. No package samples or sensitive user data were added.

## Next steps

1. With explicit authorization, build the iOS app target unsigned and verify Swift imports and links the generated framework.
2. If integration passes, plan device validation with a user-provided local package. Keep signing and IPA work deferred until separately authorized.
3. Record all build identifiers, diagnostics, memory results, and regressions in the development docs.
