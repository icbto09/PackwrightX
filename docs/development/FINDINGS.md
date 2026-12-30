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
- At the initial audit, `dotnet --info`/`dotnet --version` could not run because `dotnet` was not found; the SDK was installed in the follow-up recorded below.
- `security find-identity -v -p codesigning` returned `0 valid identities found`.

## Follow-up findings — 2026-12-30

### Verified toolchain

- The official Microsoft installer placed .NET SDK `10.0.405` under `/Users/nickolaswoodfy/.dotnet` using the `arm64` architecture. `dotnet --version` and `dotnet --list-sdks` report `10.0.405`; `file` and `xcrun lipo -archs` identify `/Users/nickolaswoodfy/.dotnet/dotnet` as ARM64. No project restore or compile was performed.
- The build script now checks `$DOTNET_ROOT` and then `$HOME/.dotnet` when `dotnet` is not on `PATH`; it does not modify shell startup files.

### Fingerprint correction

- The NativeAOT project directly references only `src/Packwright.Pkg/Packwright.Pkg.csproj`, which has no project or NuGet references. The old fingerprint omitted this source tree, so edits to the actual parser could leave an old NativeAOT stage marker apparently current.
- The corrected fingerprint includes the complete non-generated `Packwright.Pkg` tree, NativeAOT bridge/project, Swift app, ABI, Xcode project, export plist, build script, and bundled license notices. It prunes `bin`, `obj`, `.build`, DerivedData, workspace/user data, archives, app/framework/dSYM outputs, and excludes generated binary extensions.
- This is a source/project-input fingerprint. It does not establish NativeAOT compatibility or validate restore assets.

### Diagnostic privacy review

- Before the correction, the app wrote `error.localizedDescription` into the persistent log for import and metadata failures. File-provider and I/O error descriptions can contain local file paths. The logger's own OSLog fallback also interpolated a localized error (marked private), which was unnecessary diagnostic detail.
- Persisted failures now contain the stable operation label and reflected error type only. Localized error text remains available to the app UI but is not copied into persistent diagnostics or the OSLog fallback. No successful logging call includes the selected URL or path.

### Build boundary

- The `ios-arm64` NativeAOT publish and framework packaging have completed. The generated dylib is ARM64 and exports the two ABI symbols. The SwiftUI app has not been compiled or run, so end-to-end package parsing remains unverified.
- Apple signing configuration, full IPA compilation, and CI have not been run. The user explicitly deferred signing and full IPA work.

## Assumptions and unverified risks

- The initial `Packwright.Pkg` NativeAOT compile closure builds with no remaining compatibility warnings. Other optional/unused package operations and the full SwiftUI/Xcode integration remain unverified.
- Xcode can link the generated framework as configured; the app target itself has not been built. Signing/export behavior remains unverified.
- Swift parsing was syntax-checked, not type-checked against the generated framework module.
- iOS security-scoped access plus the framework's file APIs should permit reading selected URLs; device/provider behavior remains unverified.
- File sizes, memory use, and response sizing have not been measured against real packages.

## Unsuccessful approaches and causes

- Initial `git clone` into the empty workspace failed with `Operation not permitted` while creating `.git`; the workspace sandbox denied writes to repository metadata. The same authorized clone succeeded after escalation.
- Initial `git switch -c ios-development` was blocked by the sandbox's `.git` write restriction; the requested branch was created after the command was authorized.
- `xcodebuild -list` emitted simulator-service and Xcode cache/log-directory permission warnings under the sandbox, but exited successfully and listed the `PackwrightX` target and scheme. This did not compile or archive the app.
- The first native-only script invocation failed before compilation because the sandbox blocked .NET's first-use sentinel write at `/Users/nickolaswoodfy/.dotnet/10.0.405.toolpath.sentinel`. Re-running the same authorized command with the required filesystem access resolved this environment-only blocker.
- The first actual publish found `UnmanagedCallersOnly` unresolved because `Exports.cs` lacked `System.Runtime.InteropServices`. It also emitted IL3050 at `MemoryMapped.cs` lines 16, 31, and 45 from `Marshal.SizeOf(Type)` and `Marshal.PtrToStructure(nint, Type)`. Added the missing namespace and generic Marshal overloads; no warning was disabled.
- The next publish exposed IL2091 at the generic `Marshal.PtrToStructure<T>` call because its type parameter did not preserve the required public/nonpublic constructors. Added `DynamicallyAccessedMembers` annotations through the generic memory-reader/interface signatures. The following native publish completed with no warnings.
- NativeAOT then produced the dylib, but framework packaging failed because `install_name_tool -rpath @executable_path @executable_path/Frameworks` expected an `LC_RPATH` that the NativeAOT dylib did not contain. `otool -l` confirmed the absence; the app target already declares `@executable_path/Frameworks`. Removed that invalid rewrite and kept the framework `-id` rewrite. Framework packaging then passed.
- The final `--native-only` run was repeated and printed both “Skipping NativeAOT publish” and “Skipping framework packaging”, confirming the stored fingerprints resume the completed stages.

## NativeAOT build evidence — 2026-12-30

- Command: `bash scripts/build-ios-ipa.sh --native-only` (after the fixes above).
- Toolchain: .NET SDK `10.0.405`, RID `osx-arm64`, host `arm64`; Xcode 27.3 build 27C47; iOS SDK 27.3.
- Build and framework stage fingerprint: `ae98f16eb77345267b1b4bc14fed1303d5f7df7772e5628756b02f7f972e4019`.
- Packaged binary SHA-256: `58c6b8a4aaae570ab6603e7ce76fbe4614316d58c9bdb335db805069bff55d95`.
- `file` and `xcrun lipo -archs` identify the packaged executable as arm64. `nm -gU` found `_pwx_abi_version` and `_pwx_pkg_read_metadata_json`, matching the C header names. `otool -D` reports `@rpath/PackwrightXNative.framework/PackwrightXNative`.
- `otool -L` lists Apple system libraries/frameworks only: libc++, libSystem, libobjc, Swift Core/Foundation, zlib, ICU, CoreFoundation, CryptoKit, Foundation, Network, Security, and GSS. All corresponding libraries/frameworks are present in the iOS 27.3 SDK; no `libcoreclr` or `libhostfxr` dependency appears.
- `plutil -lint` passed for the generated framework plist. No package data was used. This is compile/link metadata evidence, not a runtime package parse or app integration test.

## Performance observations

No runtime or memory performance has been measured. Metadata parsing opens a package stream and projects only package header/CNT information; it does not enumerate or extract inner PFS content. The JSON two-call C contract parses once to size the response and again to fill it, so the initial UI operation intentionally performs two metadata reads. Measure this against representative local files before changing the ABI or adding caching.
