# Architecture

## Current implementation

```text
SwiftUI file importer
  └─ security-scoped URL held for the synchronous backend call
       └─ Swift BackendClient
            └─ PackwrightXNative.framework (ARM64 .dylib, NativeAOT)
                 └─ versioned C ABI, UTF-8 path and JSON response buffers
                      └─ Packwright.Pkg.Reader.PkgPackage.Open
```

The iOS frontend is SwiftUI and has no Avalonia dependency or managed runtime host. `native/PackwrightX.NativeAOT` targets `net10.0`, enables `PublishAot`, `PublishAotUsingRuntimePack`, and `NativeLib=Shared`, then exports C calling-convention functions via `UnmanagedCallersOnly`. `ios/NativeABI` supplies the public header, module map, and framework plist. The build packages the `ios-arm64` NativeAOT output as a framework for Xcode to link and embed. The first NativeAOT publish completed without warnings after replacing reflection-based Marshal calls with generic overloads and annotating constructor preservation in the generic memory-reader signatures. The Release Swift 6 app now compiles and links both C exports from the embedded ARM64 framework. The Xcode target adds `$(PROJECT_DIR)/Frameworks` to `FRAMEWORK_SEARCH_PATHS`; its runpath is `@executable_path/Frameworks`.

The C ABI currently provides `pwx_abi_version` and `pwx_pkg_read_metadata_json`. The metadata function takes a NUL-terminated UTF-8 path, caller-owned output buffer, capacity, and required-capacity pointer. It returns stable integer statuses and a UTF-8 JSON envelope. JSON is source-generated with `System.Text.Json` metadata. `nm -gU` confirmed `_pwx_abi_version` and `_pwx_pkg_read_metadata_json` in the framework. No managed object, Swift struct, or allocator-owned pointer crosses the boundary.

The Swift layer decodes a package summary and selected metadata entries. Parsing is off the UI thread. The selected document URL's security scope is acquired and released around the native operation. Processing and logs remain local. App Support contains a rotating diagnostics log; package contents, selected paths, URLs, and exception messages are not persisted. Failure records contain a stable operation label and reflected error type. The detailed localized error may still be presented in the UI.

## Dependency decisions

- NativeAOT directly references only `src/Packwright.Pkg/Packwright.Pkg.csproj` for the first slice. `PkgPackage.Open` reads CNT-backed package metadata and its handle is disposed after JSON projection.
- The first bridge does not yet route the Core reader's header-only retail FIH fallback. Invalid/unreadable packages surface a structured error response.
- The desktop app remains in `src/Packwright.App` with its current Avalonia target. No desktop project or processing engine was rewritten.
- `Packwright.Core` references `BCnEncoder.Net` and `SkiaSharp`; `Packwright.Containers` references `ZstdSharp.Port`; Core also has optional network/console-transfer services. These are outside the first native project reference graph.
- UFS2 includes Windows-only raw-device `kernel32.dll` imports. They remain available to desktop code and are not surfaced to iOS.

## Interop and failure handling

`PackwrightXNative.h` is the C source of truth for function signatures and status values. ABI additions must be versioned, documented, and mirrored in Swift. The C boundary catches ordinary managed exceptions and returns the exception type/message in JSON with a nonzero backend status; it does not suppress AOT compiler warnings. Swift may show backend error text in the UI. Persistent diagnostics record only the operation and error type, and must not copy the JSON message, selected URL/path, or package data.

## Build and packaging

`scripts/build-ios-ipa.sh` remains the resumable build implementation. The Mac mini's user-facing build checkout is `~/Developer/PackwrightX`, outside the Codex workspace. `scripts/packwrightx-build.sh` is installed locally through `~/packwrightx-build.sh`; it fetches `origin/ios-development`, requires a clean worktree, refuses local-ahead/diverged history, fast-forwards only, then runs `bash scripts/build-ios-ipa.sh --unsigned-ipa`. It never resets or stashes. A token-owned atomic lock prevents concurrent launcher builds. The public invocation is `~/packwrightx-build.sh`.

Build stage fingerprints are layered. `BACKEND_FINGERPRINT` covers the NativeAOT project, the complete directly referenced `src/Packwright.Pkg` source/configuration tree, shared .NET build configuration, build script, and toolchain. `FRAMEWORK_FINGERPRINT` adds `ios/NativeABI`. `FRONTEND_FINGERPRINT` adds the SwiftUI source, Xcode project, export settings, and bundled license files. Generated `bin`, `obj`, `.build`, DerivedData, archive/app/framework outputs, and generated binaries are excluded. A SwiftUI-only source edit therefore changes frontend stages without changing NativeAOT inputs.

The existing local stage markers were created under the former combined fingerprint (`238d2bd5cc8e121ee249ab48079abfee99a0dc8b808aba082644a1d98e62dafd`). Because it cannot prove the new backend-only input set, the first user-started launcher run will likely publish NativeAOT once and seed the split marker. This one-time cache transition was not compiled in this work.

The launcher keeps local artifacts under `~/PackwrightX-Artifacts/{Latest,Previous-Builds,Logs}`. It streams build output to Terminal and a log. Only after the build and ZIP validation succeed does it stage an IPA, SHA-256 sidecar, and provenance record, then promote the new set to `Latest`; the former latest set moves to `Previous-Builds`. A failed compile does not rotate either directory. Filenames include the full commit and UTC timestamp. Provenance records the commit, command, unsigned status, build fingerprints, toolchain versions, and digest. The launcher opens `Latest` in Finder on success. Build logs and artifacts stay local; do not copy game files into this structure or the repository.

The underlying script locates a user-local SDK under `$DOTNET_ROOT` or `$HOME/.dotnet` when `dotnet` is not on `PATH`. `DEVELOPMENT_TEAM` and a unique `BUNDLE_ID` are needed for its signed IPA path. The launcher exclusively selects unsigned IPA mode and does not configure signing. Build products and the generated framework are gitignored. Never add user packages, game files, signing material, or credentials to the repository.

The verified Mac installation is .NET SDK `10.0.405` at `/Users/nickolaswoodfy/.dotnet`, with an ARM64 Mach-O host. The first successful native build and framework evidence are recorded in the previous changelog entry. The app’s `otool -L` shows `@rpath/PackwrightXNative.framework/PackwrightXNative`; the embedded framework has only Apple system dependencies and no `libcoreclr` or `libhostfxr`. The app executable’s `LC_BUILD_VERSION` reports platform iOS, minimum 17.0, SDK 27.3; the framework executable reports platform iOS, minimum 12.2, SDK 27.3. The app and framework Info.plist minimum version is 17.0. The lower framework Mach-O minimum is compatible with the app’s iOS 17.0 deployment target.

`--unsigned-app-only` and `--unsigned-ipa` use code-signing-disabled Xcode build settings and separate resumable markers. The latter packages `Payload/PackwrightX.app` into `.build/ios-arm64/unsigned-export/PackwrightX-unsigned.ipa`. This archive is deliberately unsigned and requires a sideloading signer before installation; it is not a directly installable IPA. No Apple signing identity or provisioning profile is configured. Xcode leaves one informational AppIntents metadata warning because this app does not use AppIntents; no Swift concurrency warnings/errors remain. Launch-screen and orientation metadata are generated for both iPhone and iPad.

Microsoft documents shared NativeAOT libraries and packaging iOS shared libraries in a framework; the static-library route is not selected. See [Create and consume custom frameworks](https://learn.microsoft.com/en-us/dotnet/core/deploying/native-aot/ios-like-platforms/creating-and-consuming-custom-frameworks) and [Building native libraries](https://learn.microsoft.com/en-us/dotnet/core/deploying/native-aot/libraries).

## Future interface design

### Streaming extraction and external storage

Keep Swift responsible for document-provider URLs, security-scoped access, and destination coordination. Evolve the backend from path-only metadata calls to opaque operation handles and a stream/callback abstraction that can read/write without copying a multi-gigabyte package into app storage. Preserve bounded buffering and random-access needs of current parsers. The design is not implemented.

### Cancellation and progress

Prefer operation IDs with explicit start/cancel/close and pollable progress records. A record should report phase, completed bytes, known/unknown total bytes, and current item. Do not require arbitrary managed callbacks onto Swift threads until threading and lifetime rules are specified. Cancellation must be cooperative inside existing engine loops; the ABI alone cannot stop a synchronous operation safely.

### RecompileX

Place future RecompileX support behind a separate backend adapter and capability description. Keep the Swift UI dependent on stable operation/capability contracts rather than RecompileX internals. Packwright's current package engine and RecompileX should be independently selectable where features overlap. No RecompileX code or API dependency exists yet.

## Licensing

The repository's GPL-3.0 license and third-party attribution remain in force. The app bundles `LICENSE` and `THIRD_PARTY_NOTICES.md` into a legal view. Any binary distribution needs corresponding source and a review of GPLv3 User Product/install-information requirements for the chosen distribution method.
