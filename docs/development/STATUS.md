# Development status

**Phase:** Phase 1 — native iOS foundation and package metadata.

**Branch:** `ios-development` from baseline `f5d7c3bd7254d04638d281331a56ea3998f55080`.

**Latest source update:** `04bb57a9808da083d04beccf0a3c076861d49e67` (`Prepare PackwrightX NativeAOT preflight [skip ci]`).

**Readiness:** **Ready for the first NativeAOT-only build when explicitly authorized.** The SDK and ARM64 host were verified; compilation has not been started. **Not ready for a full IPA.** Defer Apple signing setup and IPA compilation until the backend passes NativeAOT validation.

## Completed

- SwiftUI shell, versioned C ABI, real CNT-backed `Packwright.Pkg` metadata path, persistent diagnostics, and resumable single-script workflow are in place.
- .NET SDK `10.0.405` installed in `/Users/nickolaswoodfy/.dotnet`; SDK and host executable both report ARM64.
- Fingerprint now includes the referenced `src/Packwright.Pkg` project and prunes generated directories/artifacts.
- Persisted diagnostic error events omit raw exception messages and local paths.
- `AGENTS.md` makes the documentation, fingerprint, logging, and build-order rules mandatory.

## Active work and limits

- First NativeAOT publish and AOT warning review are pending explicit user authorization. Compatibility remains unverified.
- Apple signing setup, full IPA compilation, device testing, retail FIH fallback, and extraction interfaces remain outstanding.
- Xcode 27.3 (27C47), iOS SDK 27.3, and Swift 6.4.4 were observed. No build or CI was run in this update.

## Next steps

1. After explicit authorization, run `scripts/build-ios-ipa.sh --native-only` and resolve all NativeAOT warnings/errors without suppression.
2. Review the produced ARM64 framework and link behavior; record exact output and diagnostics in `TESTING.md`.
3. Only after backend validation, set up Apple signing and request authorization for full IPA compilation/export.
4. Install on ARM64 iOS hardware and parse a user-provided local package without adding it to Git or logs.
