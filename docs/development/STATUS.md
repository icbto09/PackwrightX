# Development status

**Phase:** Phase 1 — native iOS frontend and package metadata.

**Branch:** `ios-development`, based on `f5d7c3bd7254d04638d281331a56ea3998f55080`.

**Latest source update:** `2e5a89868901e5a32c709bdd901605da870bf45c` (`Build unsigned PackwrightX iOS app [skip ci]`).

**Readiness:** **SwiftUI/Xcode integration and unsigned IPA packaging passed.** The app links the NativeAOT framework for arm64. The app Mach-O minimum is iOS 17.0; the embedded framework Mach-O minimum is iOS 12.2. The generated IPA is unsigned and must be re-signed by a sideloading tool before iOS can install it. No iPhone installation or functional package test has run.

## Completed

- The Swift 6 app imports and links `PackwrightXNative`; `nm` confirms both C ABI references resolve from the embedded framework.
- `bash scripts/build-ios-ipa.sh --unsigned-ipa` builds the Release iOS app with signing disabled and packages `Payload/PackwrightX.app` into an unsigned IPA.
- App and framework executables are arm64. The app’s actual Mach-O `LC_BUILD_VERSION` reports iOS 17.0; the framework reports iOS 12.2. Both use the iOS 27.3 SDK.
- A repeat unsigned IPA run skipped NativeAOT publish, framework packaging, Xcode app build, and IPA packaging.
- Build outputs remain ignored. No signing identity, provisioning profile, CI, or game package was used.

## Active work and limits

- Xcode emits one nonfatal AppIntents metadata warning because the app does not link AppIntents. No Swift concurrency errors were reported. Launch-screen and orientation warnings were fixed.
- The unsigned IPA is not directly installable. First iPhone testing needs a sideloading tool to re-sign it and a suitable device/profile; signing configuration remains deferred.
- Runtime package parsing, device behavior, memory usage, and diagnostics on hardware remain unverified.

## Next steps

1. Select an authorized sideloading/re-signing path without committing credentials or provisioning material.
2. Install on an ARM64 iPhone and parse a user-provided local CNT-backed package; record device/build IDs and path-free diagnostic results.
3. Keep Apple signing setup and the signed IPA workflow deferred until explicitly authorized.
