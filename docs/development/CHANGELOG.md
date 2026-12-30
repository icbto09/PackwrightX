# Development changelog

Chronological record of PackwrightX development work. Validation status distinguishes static checks from builds and device results. Never include game files or secrets in this log.

## 2026-12-30 — Phase 1 foundation and documentation bootstrap

- **Commit:** pending until the bootstrap change is committed; the exact source/documentation commit ID will be backfilled in the next ledger update.
- **Base:** `f5d7c3bd7254d04638d281331a56ea3998f55080` (`main` / `origin/main` at preparation time).
- **Affected files:** `.gitignore`, `README.md`, `AGENTS.md`, `docs/IOS_PHASE1.md`, all seven files under `docs/development/`, `native/PackwrightX.NativeAOT/PackwrightX.NativeAOT.csproj`, `native/PackwrightX.NativeAOT/Exports.cs`, `ios/PackwrightX.xcodeproj/project.pbxproj`, `ios/PackwrightX.xcodeproj/xcshareddata/xcschemes/PackwrightX.xcscheme`, `ios/NativeABI/Info.plist`, `ios/NativeABI/PackwrightXNative.h`, `ios/NativeABI/module.modulemap`, `ios/ExportOptions.plist`, all four `ios/PackwrightX/*.swift` files, and `scripts/build-ios-ipa.sh`.
- **Rationale:** establish a native SwiftUI shell, a narrow NativeAOT C interface to the existing package engine, local metadata parsing/logging, a resumable macOS IPA workflow, and permanent development records without rewriting the desktop UI or processing engine.
- **Implementation:** NativeAOT shared iOS framework exports ABI version and a two-call UTF-8 JSON metadata function. The Swift app selects a file using the system importer and invokes the C ABI. The native project references `Packwright.Pkg` directly and disposes the opened package. Build script has native-only and full IPA modes. GPL and third-party notices are bundled into the app.
- **Validation:** `bash -n` passed; `plutil -lint` passed for the app framework plist, export plist, and Xcode project; Swift frontend syntax parsing passed; `xcodebuild -list` recognized the `PackwrightX` target/scheme; `git diff --check` passed. **Not run:** .NET compilation/publish, NativeAOT analysis, Xcode build/archive, IPA export, device run, automated test suite, or CI.
- **Readiness:** not ready for first NativeAOT publish because .NET 10 is absent. End-to-end IPA also lacks a configured signing identity/team. See `STATUS.md`, `FINDINGS.md`, and `TESTING.md`.

## 2026-12-30 — Toolchain and source audit discoveries

- **Commit:** recorded with the Phase 1 bootstrap commit; this entry is part of the same initial change.
- **Affected files:** `docs/IOS_PHASE1.md`, `docs/development/ARCHITECTURE.md`, `docs/development/FINDINGS.md`, `docs/development/TESTING.md`, `docs/development/STATUS.md`.
- **Rationale:** retain exact audit scope, toolchain evidence, known risks, and unsuccessful environment operations so future sessions do not treat unbuilt code as proven.
- **Evidence:** Xcode 27.3 build 27C47, iOS SDK 27.3, Swift 6.4.4; `dotnet` command absent; code-signing identity query returned zero. The desktop app uses Avalonia; UFS2 contains Windows `kernel32.dll` raw-drive P/Invoke; Core has SkiaSharp/BCnEncoder references and network/console services; the initial NativeAOT project avoids those by referencing `Packwright.Pkg` directly.
- **Validation:** source searches and project-file review only for backend compatibility. NativeAOT compatibility remains unverified until a real publish.

## Commit-hash maintenance note

The initial bootstrap entry is written before its commit exists. Per `AGENTS.md`, its exact hash is to be added by the next ledger update after the commit is created. A commit cannot contain its own final object ID; the current documentation-maintenance commit is therefore also identified by Git history and the session handoff.
