# Development status

**Phase:** Phase 1 — native iOS frontend and package metadata.

**Branch:** `ios-development`, based on `f5d7c3bd7254d04638d281331a56ea3998f55080`.

**Latest source update:** `f369a528c8e63aa95380d020f86cf1c789890fa5` (`Add local PackwrightX build launcher [skip ci]`).

**Readiness:** **Local launcher is ready for a user-started build.** It updates only a clean, non-ahead `ios-development` checkout, preserves resumable stages, and archives successful unsigned IPAs locally. No build was started while implementing it. The existing app and unsigned IPA integration has passed, but an unsigned IPA still needs re-signing before iOS can install it. No iPhone installation or functional package test has run.

**Cache note:** the current local stage marker (`238d2bd5cc8e121ee249ab48079abfee99a0dc8b808aba082644a1d98e62dafd`) uses the prior combined fingerprint. The first launcher build will likely republish NativeAOT once to establish the new backend-only marker; later SwiftUI-only changes will leave that marker current.

**Mac checkout:** the build launcher now points to `~/Developer/PackwrightX`, outside the Codex workspace, with `origin` set to the GitHub repository. The relocated checkout is clean and tracks `origin/ios-development`; the existing `.build`, NativeAOT/Pkg `bin` and `obj`, and generated framework caches are preserved. The home launcher `--help` path succeeds from that checkout; no normal build command was run.

## Completed

- The Swift 6 app imports and links `PackwrightXNative`; `nm` confirms both C ABI references resolve from the embedded framework.
- `bash scripts/build-ios-ipa.sh --unsigned-ipa` builds the Release iOS app with signing disabled and packages `Payload/PackwrightX.app` into an unsigned IPA.
- App and framework executables are arm64. The app’s actual Mach-O `LC_BUILD_VERSION` reports iOS 17.0; the framework reports iOS 12.2. Both use the iOS 27.3 SDK.
- A repeat unsigned IPA run skipped NativeAOT publish, framework packaging, Xcode app build, and IPA packaging.
- Build outputs remain ignored. No signing identity, provisioning profile, CI, or game package was used.
- `~/packwrightx-build.sh` is the local one-line launcher. It uses an atomic lock, preserves `Latest` on failed builds, and stores successful artifacts, checksums, provenance, and logs under `~/PackwrightX-Artifacts/`.
- NativeAOT, framework, and frontend fingerprints are separated. SwiftUI-only source changes do not enter the backend fingerprint.

## Active work and limits

- Xcode emits one nonfatal AppIntents metadata warning because the app does not link AppIntents. No Swift concurrency errors were reported. Launch-screen and orientation warnings were fixed.
- The unsigned IPA is not directly installable. First iPhone testing needs a sideloading tool to re-sign it and a suitable device/profile; signing configuration remains deferred.
- Runtime package parsing, device behavior, memory usage, and diagnostics on hardware remain unverified.

## Next steps

1. Run `~/packwrightx-build.sh` from Terminal when ready; the launcher was not run here because it initiates the build.
2. Select an authorized sideloading/re-signing path without committing credentials or provisioning material.
3. Install on an ARM64 iPhone and parse a user-provided local CNT-backed package; record device/build IDs and path-free diagnostic results.
4. Keep Apple signing setup and the signed IPA workflow deferred until explicitly authorized.
