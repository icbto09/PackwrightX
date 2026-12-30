# Findings

This file separates inspected facts from hypotheses and untested work. Evidence date: 2026-12-30.

## Verified repository findings

- The checkout started at `f5d7c3bd7254d04638d281331a56ea3998f55080`; `ios-development` was created from that baseline. At initial remote inspection, `origin/ios-development` did not exist; `origin/main` pointed at the baseline.
- Backend projects target `net10.0`. `Packwright.Pkg` has no explicit NuGet package reference and enables unsafe blocks. It uses managed streams, binary primitives, crypto, and PFS readers.
- `PkgPackage.Open` parses CNT-backed PKG metadata through `FileStream`. The new native bridge owns/disposes the returned `PkgPackage` after making a DTO projection. Header-only retail fallback is not routed in the current bridge.
- `Packwright.Core` references `BCnEncoder.Net` 2.3.0, `SkiaSharp` 2.88.9, Containers, UFS2, and Pkg. `Packwright.Containers` references `ZstdSharp.Port` 0.8.6. The NativeAOT project directly references Pkg only.
- `src/Packwright.Ufs2/DriveIO.cs` is attributed `[SupportedOSPlatform("windows")]` and declares `kernel32.dll` P/Invokes for raw devices. Do not call this from the iOS path.
- Pkg source contains `MemoryMappedViewAccessor` adapters in older PFS helpers. The initial CNT metadata path uses `FileStream`; a source search found no backend `MemoryMappedFile.CreateFromFile` call. Future inner-image extraction still needs platform validation.
- CRC-32C checks `Sse42.X64.IsSupported` and uses a table fallback when that path is unavailable. ARM64 execution has not been observed.
- Core contains HTTP update/title/store lookup and TCP/FTP console transfer code. The iOS slice neither references Core nor calls network services.
- `src/Packwright.App` is the existing Avalonia desktop app (`WinExe`, `Avalonia.Desktop`) and includes desktop shell/process, registry, window, and storage-provider behavior. It remains untouched by this iOS scaffold.
- No `System.Drawing`, explicit `Assembly.Load`/`AssemblyLoadContext`, or `Reflection.Emit` use was found in the audited backend directories. This is a source-search finding, not a NativeAOT proof.

## Verified Mac toolchain evidence

- `xcode-select -p`: `/Applications/Xcode.app/Contents/Developer`.
- `xcodebuild -version`: Xcode 27.3, build 27C47.
- `xcrun --sdk iphoneos --show-sdk-version`: 27.3; simulator SDK also 27.3.
- `swift --version`: Apple Swift 6.4.4, target `arm64-apple-macosx27.0.0`.
- Xcode `clang`, `swift`, and SDK tools are present.
- `dotnet --info`/`dotnet --version` could not run because `dotnet` is not found; no .NET SDK inventory or NativeAOT publish is available.
- `security find-identity -v -p codesigning` returned `0 valid identities found`.

## Assumptions and unverified risks

- The .NET 10 NativeAOT runtime pack should be obtainable by the SDK's publish/restore process; this Mac could not test it because the SDK is absent.
- The current Pkg metadata call graph may be NativeAOT-compatible, but only an actual publish with zero unresolved trim/AOT warnings can establish that.
- Xcode can link, embed, sign, and export the generated `.dylib` framework as configured; the project has not been built or signed.
- Swift parsing was syntax-checked, not type-checked against the generated framework module.
- iOS security-scoped access plus the framework's file APIs should permit reading selected URLs; device/provider behavior remains unverified.
- File sizes, memory use, and response sizing have not been measured against real packages.

## Unsuccessful approaches and causes

- Initial `git clone` into the empty workspace failed with `Operation not permitted` while creating `.git`; the workspace sandbox denied writes to repository metadata. The same authorized clone succeeded after escalation.
- Initial `git switch -c ios-development` was blocked by the sandbox's `.git` write restriction; the requested branch was created after the command was authorized.
- `xcodebuild -list` emitted simulator-service and Xcode cache/log-directory permission warnings under the sandbox, but exited successfully and listed the `PackwrightX` target and scheme. This did not compile or archive the app.
- No NativeAOT or app build was attempted and failed. The first such attempt remains pending, not a known code failure.

## Performance observations

No runtime or memory performance has been measured. Metadata parsing opens a package stream and projects only package header/CNT information; it does not enumerate or extract inner PFS content. The JSON two-call C contract parses once to size the response and again to fill it, so the initial UI operation intentionally performs two metadata reads. Measure this against representative local files before changing the ABI or adding caching.
