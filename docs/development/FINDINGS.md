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

- Historical ABI 1 `ios-arm64` NativeAOT publish, framework packaging, SwiftUI link, and unsigned IPA checks completed. Separately, the user reports ABI 3 NativeAOT compilation and framework packaging succeeded at commit `669dba47e4941b07ee51b52fdb342d10b63499b1`, but that build's SwiftUI compile stopped at an unsupported modifier. A later user report records successful physical-device extraction; the tested binary identity is unavailable, and other runtime behavior remains unverified.
- Apple signing configuration, signed IPA compilation/export, and CI have not been run. The user explicitly deferred signing and the signed IPA workflow.

## Assumptions and unverified risks

- The prior ABI 1 `Packwright.Pkg` NativeAOT closure and SwiftUI framework link compiled successfully. ABI 3 NativeAOT compilation and framework packaging are user-reported successes at commit `669dba47e4941b07ee51b52fdb342d10b63499b1`; ABI 3 C symbol inspection and app linking are not yet recorded.
- The user reports an installed app successfully parsed metadata on a physical device and later reports successful Phase 2 extraction. Device/build IDs were not provided, so neither result can be tied to an exact source revision.
- Swift source at commit `669dba47e4941b07ee51b52fdb342d10b63499b1` failed compilation at `ContentView.swift:249:22` because `Text` has no `accessibilityLiveRegion` member. The modifier is removed in the current source, which remains uncompiled. Other compile errors, if any, remain unknown.
- File import metadata parsing and one Phase 2 Files extraction worked per user report. Folder-provider type and USB-C use are unknown; broader security-scoped access, provider coordination, and external-storage behavior remain untested.
- PFS index size, app memory, extraction speed, cancellation latency, capacity accuracy and provider-specific behavior have not been measured.

## Unsuccessful approaches and causes

- Initial `git clone` into the empty workspace failed with `Operation not permitted` while creating `.git`; the workspace sandbox denied writes to repository metadata. The same authorized clone succeeded after escalation.
- Initial `git switch -c ios-development` was blocked by the sandbox's `.git` write restriction; the requested branch was created after the command was authorized.
- `xcodebuild -list` emitted simulator-service and Xcode cache/log-directory permission warnings under the sandbox, but exited successfully and listed the `PackwrightX` target and scheme. This did not compile or archive the app.
- The first native-only script invocation failed before compilation because the sandbox blocked .NET's first-use sentinel write at `/Users/nickolaswoodfy/.dotnet/10.0.405.toolpath.sentinel`. Re-running the same authorized command with the required filesystem access resolved this environment-only blocker.
- The first actual publish found `UnmanagedCallersOnly` unresolved because `Exports.cs` lacked `System.Runtime.InteropServices`. It also emitted IL3050 at `MemoryMapped.cs` lines 16, 31, and 45 from `Marshal.SizeOf(Type)` and `Marshal.PtrToStructure(nint, Type)`. Added the missing namespace and generic Marshal overloads; no warning was disabled.
- The next publish exposed IL2091 at the generic `Marshal.PtrToStructure<T>` call because its type parameter did not preserve the required public/nonpublic constructors. Added `DynamicallyAccessedMembers` annotations through the generic memory-reader/interface signatures. The following native publish completed with no warnings.
- NativeAOT then produced the dylib, but framework packaging failed because `install_name_tool -rpath @executable_path @executable_path/Frameworks` expected an `LC_RPATH` that the NativeAOT dylib did not contain. `otool -l` confirmed the absence; the app target already declares `@executable_path/Frameworks`. Removed that invalid rewrite and kept the framework `-id` rewrite. Framework packaging then passed.
- The final `--native-only` run was repeated and printed both “Skipping NativeAOT publish” and “Skipping framework packaging”, confirming the stored fingerprints resume the completed stages.
- The first unsigned Xcode build could not resolve `PackwrightXNative` from `BackendClient.swift` even though the framework was present in the project group and link/embed phases. Xcode's Swift frontend had no `-F` path for `ios/Frameworks`; adding `$(PROJECT_DIR)/Frameworks` to Debug/Release `FRAMEWORK_SEARCH_PATHS` fixed module import and link.
- The first Xcode app build warned that interface orientations and a launch configuration were unspecified. Added the iPhone/iPad orientation lists and generated launch-screen settings from the installed Xcode SwiftUI template. Those warnings disappeared in the final build. Xcode still prints one nonfatal AppIntents metadata warning because the target does not depend on AppIntents; this is unrelated to the app's Swift concurrency and is left visible.

## NativeAOT build evidence — 2026-12-30

- Command: `bash scripts/build-ios-ipa.sh --native-only` (after the fixes above).
- Toolchain: .NET SDK `10.0.405`, RID `osx-arm64`, host `arm64`; Xcode 27.3 build 27C47; iOS SDK 27.3.
- Build and framework stage fingerprint: `ae98f16eb77345267b1b4bc14fed1303d5f7df7772e5628756b02f7f972e4019`.
- Packaged binary SHA-256: `58c6b8a4aaae570ab6603e7ce76fbe4614316d58c9bdb335db805069bff55d95`.
- `file` and `xcrun lipo -archs` identify the packaged executable as arm64. `nm -gU` found `_pwx_abi_version` and `_pwx_pkg_read_metadata_json`, matching the C header names. `otool -D` reports `@rpath/PackwrightXNative.framework/PackwrightXNative`.
- `otool -L` lists Apple system libraries/frameworks only: libc++, libSystem, libobjc, Swift Core/Foundation, zlib, ICU, CoreFoundation, CryptoKit, Foundation, Network, Security, and GSS. All corresponding libraries/frameworks are present in the iOS 27.3 SDK; no `libcoreclr` or `libhostfxr` dependency appears.
- `plutil -lint` passed for the generated framework plist. No package data was used. This is compile/link metadata evidence, not a runtime package parse or app integration test.

## SwiftUI/Xcode integration evidence — 2026-12-30

- Command: `bash scripts/build-ios-ipa.sh --unsigned-ipa`. The Xcode command used Release, `generic/platform=iOS`, Swift 6, `CODE_SIGNING_ALLOWED=NO`, `CODE_SIGNING_REQUIRED=NO`, an empty `CODE_SIGN_IDENTITY`, and an empty `DEVELOPMENT_TEAM`. No provisioning or signing operation was requested.
- Xcode build description signature: `a963e30b914cebfa2e39a40ea16c6894` (final app build). `BUILD SUCCEEDED`. There were no Swift compile errors or Swift concurrency diagnostics. One visible nonfatal warning remains: AppIntents metadata extraction skipped because no AppIntents framework is linked.
- `nm -m` on the app executable lists `_pwx_abi_version` and `_pwx_pkg_read_metadata_json` as undefined external symbols from `PackwrightXNative`; `otool -L` lists the matching `@rpath/PackwrightXNative.framework/PackwrightXNative` dependency. The embedded framework exists at `PackwrightX.app/Frameworks/PackwrightXNative.framework`.
- `file` and `xcrun lipo -archs` report arm64 for app and framework. `xcrun vtool -show-build` reports app Mach-O platform iOS, `minos 17.0`, SDK 27.3; framework Mach-O platform iOS, `minos 12.2`, SDK 27.3. Both Info.plists declare `MinimumOSVersion` 17.0; the app's deployment floor is therefore iOS 17.0.
- Unsigned IPA: `.build/ios-arm64/unsigned-export/PackwrightX-unsigned.ipa`. `unzip -tq` passed and archive listing contains `Payload/PackwrightX.app/Info.plist` plus the embedded framework executable. No `_CodeSignature` directory exists. This archive requires a sideload tool to re-sign before installation.
- Native/framework fingerprint: `238d2bd5cc8e121ee249ab48079abfee99a0dc8b808aba082644a1d98e62dafd`. Unsigned app/IPA fingerprint: `91410b7b31d8e783e8b1cb0b51f63dfac787917c543c04ea80cb1305ae55cb67`. App executable SHA-256: `c1dab6c5586fe6637d117790e4d6483b6983467b9c6dedd43a95a419bbb29999`. Embedded framework SHA-256: `9416bd36b5549f634a5d352f7a24f652cb30d8878ef08fe884ce0f4152589030`. IPA SHA-256: `c0a66013c6855a13e07222e2fd818bc71ea9e30b0762440f3a3c73d8123bd1e5`.
- A repeat `--unsigned-ipa` run skipped NativeAOT publish, framework packaging, the Xcode app build, and IPA packaging while rechecking architecture/minimum-version metadata. No iPhone or functional metadata test has run.

## Performance observations

No runtime or memory performance has been measured. Metadata parsing opens a package stream and projects only package header/CNT information; it does not enumerate or extract inner PFS content. The JSON two-call C contract parses once to size the response and again to fill it, so the initial UI operation intentionally performs two metadata reads. Measure this against representative local files before changing the ABI or adding caching.

## Local launcher and artifact workflow — 2026-12-30

### Verified by source review

- `scripts/packwrightx-build.sh` resolves a home-directory symlink to the tracked script, takes an atomic per-user lock, checks the branch and complete worktree status, fetches only `origin/ios-development`, and permits only a fast-forward. A local-only commit or divergence stops before the build; there is no reset, rebase, or stash path.
- The launcher re-executes after a fast-forward so it runs the newly updated script. A token stored in the lock directory carries lock ownership across that handoff. A pre-existing lock is never removed automatically; a stale lock requires manual inspection.
- The launcher uses the existing `scripts/build-ios-ipa.sh --unsigned-ipa` path and pipes output through `tee` so Terminal remains live and a local log is retained.
- Artifact promotion is post-build. The IPA is ZIP-tested, copied to a same-filesystem staging directory, checksummed, checksum-verified, and given a provenance record before `Latest` is changed. An old successful three-file set is moved as one directory into `Previous-Builds`.
- SHA sidecars and provenance contain the output artifact name, digest, commit, UTC timestamp, stage fingerprints, and tool versions. They do not contain selected package paths or package contents.
- NativeAOT, framework, and frontend input trees are now separate. A Swift-only source edit is not in the backend input set. Build-script or backend/toolchain changes intentionally invalidate backend work; ABI-only changes invalidate framework and frontend; app/Xcode source changes invalidate frontend stages only.
- The current generated native/framework stage marker is `238d2bd5cc8e121ee249ab48079abfee99a0dc8b808aba082644a1d98e62dafd`, from the former combined scheme. It cannot prove the new backend-only fingerprint. The first user-started build is therefore expected to republish NativeAOT once; this cache migration has not been run.

### Not yet observed

- The launcher was not invoked because its normal path starts the IPA workflow. Network fast-forward behavior, lock contention, failure preservation, Finder launch, checksum archive creation, and actual skip behavior under a Swift-only change have not been exercised end to end.
- Static review does not prove that all current or future indirect .NET build imports are included; shared root build files and the direct project-reference tree are included, but new external project references must be added to the fingerprint closure.
- Xcode and compiler logs are local under `Logs` and can include checkout/build paths. They are not uploaded or committed by the launcher; review before sharing a log externally.

## Mac Terminal access and checkout relocation — 2026-12-30

### Verified

- The launcher symlink initially targeted the checkout at `~/Documents/Codex/2026-12-30/please-begin-phase-1-development-of`. The Codex ancestor carries `com.apple.macl` metadata, and `~/Documents` has an ACL entry denying delete. The user reported Terminal returned `Operation not permitted`; the path is inside the protected Codex workspace. No ACL or privacy permissions were changed.
- The original checkout was clean on `ios-development` at `7a91d946f7d263d675819b6b8be9cbbb8741a399`. A local clone with full Git history was created at `~/Developer/PackwrightX` on the same branch and commit.
- Copied the ignored `.build`, `ios/Frameworks`, `native/PackwrightX.NativeAOT/{bin,obj}`, and `src/Packwright.Pkg/{bin,obj}` trees. SHA-256 comparisons passed for the NativeAOT dylib, packaged framework binary, unsigned IPA, and stage marker files. The copied unsigned IPA digest remains `c0a66013c6855a13e07222e2fd818bc71ea9e30b0762440f3a3c73d8123bd1e5`.
- Repointed `~/packwrightx-build.sh` to `~/Developer/PackwrightX/scripts/packwrightx-build.sh`. `bash ~/packwrightx-build.sh --help` and `bash -n` passed with the shell working directory at the relocated checkout. `~/Developer` and the new checkout show no ACL entries in `ls -le`.
- **Failed setup found and corrected:** cloning from the local Codex path initially set the new checkout's `origin` to that local path. The first sync output exposed this; `origin` was changed to `https://github.com/icbto09/PackwrightX.git`, then GitHub fetch completed and the clean checkout was verified at the current remote tip. The launcher will no longer need the protected Codex path for `origin` fetches.
- A direct native Terminal UI check was blocked by the computer-use tool's app safety policy, not by a macOS permission response. The help command was verified through the shell at the new path; no compile, build, launcher fetch, signing, or CI command ran.

### Assessment

The old path was inside a protected Codex workspace and is consistent with the reported Terminal access error. Moving the user-facing checkout to `~/Developer/PackwrightX` avoids that location without granting Terminal Full Disk Access or changing ACLs. A user-started normal launcher run remains the final verification of Git fetch/fast-forward and build access.

## Phase 2 source review and user-reported metadata test — 2026-12-30

Initial Phase 2 implementation commit: `92dca0fc412608ff6258010e9270d4e69aa746ef`. Its ABI 3 hardening was included in the later user-reported build at `669dba47e4941b07ee51b52fdb342d10b63499b1`.

### User-reported device evidence

- The user reports a physical iPhone opened a 33.91 GB PRAGMATA FPKG, content ID `PPSA02530`, identified format version 3, and returned 28 metadata entries including names, sizes and encryption flags.
- This is successful Phase 1 metadata evidence only. The device model, iOS version, app build ID/hash and diagnostic export were not included in the report. It does not validate Phase 2 extraction.

### Verified source facts (not compiled in this phase)

- Existing `PkgPackage.Files` and `.Directories` expose the inner PFS index. `OpenFile(PkgFile)` provides streams, and `ExtractTo` already writes files one at a time. It uses a 1 MiB transfer array and buffered file streams; it does not load the multi-gigabyte payload into a Swift buffer.
- The PFS index is built in memory and scales with entry count. ABI 2 also projects all files/directories to JSON and Swift decodes them. A 64 MiB capped JSON writer bounds response serialization; it does not make the PFS index/decoded object graph constant-memory. Oversized responses return status 6. No paging is implemented.
- `ExtractTo` stages output beside the final directory and moves the staging folder into place only after successful extraction. It requires the final directory not to exist.
- The engine previously checked cancellation only between files and swallowed an `IOException` if staging cleanup failed. Phase 2 source now checks cancellation before/after each 1 MiB read and wraps extraction plus cleanup errors in `AggregateException` if cleanup also fails. Neither behavior has runtime validation yet.
- `BackendClient` holds the package scope and coordinates package reads. The UI holds package and destination scopes through extraction completion; a coordinated destination-folder write is held until the NativeAOT operation reaches terminal state. The Files folder importer allows the user to select locations exposed by Files, including external USB-C storage when present; no physical USB-C test was run.
- Storage preflight requires PFS payload and exported metadata bytes plus `max(5%, 128 MiB)`. It fails closed when both capacity resource values are unavailable. This is a preflight check, not a guarantee that capacity cannot change during extraction.
- Swift shows every metadata entry and a lazy `List` of PFS directories/files. It polls extraction progress at 250 ms, estimates smoothed throughput and remaining time, and can request cancellation. Diagnostic export uses the existing 2 MB rotated path-free log and the system file exporter. These are source observations only.
- Initial ABI 2 source added file inspection and extraction operations. Its symbol export, AOT worker support, Swift import/link, and framework properties were unverified.

### Unsuccessful approaches / limitations

- The first user-started Phase 2 build stopped in SwiftUI compilation at `ContentView.swift:249:22`: `value of type 'Text' has no member 'accessibilityLiveRegion'`. The unsupported modifier was removed. NativeAOT compilation and framework packaging had already succeeded according to the user. A later device extraction report indicates a working app was used, but does not identify the tested source revision. Provider support and the outstanding UI/runtime behaviors remain unverified.
- An initial inspection implementation would have serialized a full response and checked its size after allocating it. Source review identified that this did not enforce a response-memory ceiling. It was replaced by a capped `IBufferWriter<byte>` that stops JSON serialization at 64 MiB and copies directly from the writer into the caller buffer. The native serializer buffer and C output buffer can each be up to 64 MiB; Swift's response bytes/Data and decoded values add further transient memory. The PFS index/DTO projections also scale with entry count, and no large-index benchmark exists.
- Apple's directory-picker guidance requires coordinated file operations in addition to security-scoped access. The first Phase 2 draft relied only on the scope and direct paths; this was corrected to coordinate reads and hold a coordinated write over the destination folder during extraction. This is source-reviewed and still needs file-provider/USB-C device validation.

## Phase 2 extraction hardening — source review, 2026-12-30

At the time this source-review section was written, these changes had no device evidence. ABI 3 NativeAOT compilation and framework packaging are user-reported successes at commit `669dba47e4941b07ee51b52fdb342d10b63499b1`; SwiftUI compilation failed as recorded below. The later physical-device extraction report is recorded in its own section, but does not identify the tested source revision.

### Verified in source

- The native JSON function now calls the source-generated `JsonSerializer.Serialize(Utf8JsonWriter, response, JsonTypeInfo<T>)` overload. Its writer is an `IBufferWriter<byte>` with a 64 MiB maximum and throws before growth can exceed that cap. This is source inspection only.
- The earlier source passed the bounded `IBufferWriter<byte>` directly to the source-generated overload. That overload requires an `Utf8JsonWriter`; the call was corrected before a build. No compiler failure was recorded because compilation was not authorized.
- Swift rereads the current required capacity for every attempt and retries at most four times if the response grew between the size query and write, the output lacks a NUL terminator, or JSON decoding fails. A too-large response is returned explicitly. Repeated stable malformed JSON therefore terminates with an error instead of retrying forever.
- The 250 ms progress JSON loop has a five-minute no-observable-progress watchdog and a 24-hour total limit. A terminal native wait export uses a `TaskCompletionSource` signal and waits for at most 30 seconds per call; cancellation/error drain no longer repeatedly allocates/decodes progress JSON. It can continue waiting if a native file operation does not return, because the security-scoped URLs and coordinated destination write must remain valid until the worker actually terminates.
- The C# extraction now sets `includeMetadata: true`, matching desktop `Ps5PackageExtraction.ExtractAsync`. It uses the same package entry filename map, writes real non-system metadata entries under `sce_sys`, and creates every indexed PFS directory even if empty. It does not create synthetic title files. The output path has the PFS user root at its top level; RecompileX compatibility assumes the input package itself contains the needed `eboot.bin` and metadata. At the time this source-review note was written, this shape had not been run through RecompileX; the later PRAGMATA acceptance/conversion result is recorded below.
- `Path.GetRelativePath` containment replaces a case-insensitive string-prefix comparison. On case-sensitive external volumes, the old check could consider `/root/Other/...` beneath `/root/other/`; the canonical-relative check rejects traversal using host path semantics.
- Abandoned stage removal is limited to an exact final-name prefix, valid GUID suffix, non-symlink stage and marker, and marker containing the matching GUID. A same-destination `CreateNew`/delete-on-close lock serializes recovery and extraction. A stale lock that survives process exit fails closed instead of opening and later deleting a pre-existing file. Unmarked matching folders are deliberately left alone. A process crash in the tiny interval before marker write or after marker deletion but before directory move can leave an unmarked orphan; recovery does not guess that it is safe to delete.
- Payload reads remain 1 MiB and cancellation is checked before and after each read. Metadata uses the existing `ReadEntry` array API one entry at a time, so an unusually large metadata entry can allocate a correspondingly large array. Index, DTO, and decoded UI memory also scale with entry count.

### Source-review corrections made before validation

- The first lock draft used `OpenOrCreate` with delete-on-close, which could open and later delete a pre-existing unrelated sibling file. It now uses `CreateNew`; if a stale lock survives a process exit, extraction fails closed rather than replacing it.
- The first lock draft also assumed the destination parent already existed. `ExtractTo` previously created parent directories through stage creation, so the helper now creates the destination parent before taking the lock to preserve desktop behavior.
- The first metadata collision set was case-insensitive, which could omit an entry on a case-sensitive volume. It now filters exact duplicate paths and checks `File.Exists` when writing, matching the desktop engine's no-overwrite behavior on the actual volume. This collision behavior has not been device-tested.
- SwiftUI compatibility review found `ContentUnavailableView` (iOS 17) and APIs such as `NavigationStack` and `LabeledContent` (iOS 16) within the configured iOS 17 deployment floor. File importer/exporter and remaining accessibility/text/material modifiers are older APIs. No other modifier newer than the deployment target was identified by source review. Removing the unsupported live-region modifier leaves ordinary accessible status text; extraction progress retains its accessibility label/value. The source review was not compiler validation, though a later user-reported device run indicates a working app was used without tying it to this source revision.

### Compatibility/validation boundary

- ABI 3 is now declared by the C header and Swift client and exports `pwx_pkg_extract_wait_terminal`. The NativeAOT export, Swift importer, C# task/threading behavior, and concurrency diagnostics have not been compiled or linked.
- At the time this compatibility note was written, ABI 3 NativeAOT compilation and framework packaging were user-reported as completed, C exports had not been independently inspected, and SwiftUI integration had failed to compile. The later device report confirms a working Files extraction/RecompileX path but does not supply symbols, exact source/build identity, or Mach-O inspection. External storage and the other listed Phase 2 behaviors remain unverified. The local launcher and fingerprint scripts were not changed.

## Phase 2 physical-device extraction — user-reported, 2026-12-30

- The user reports extracting a 33.91 GB PRAGMATA FPKG (`PPSA02530`) on a physical device in 200 seconds. The app created an output folder in Files with 17 top-level items, recorded no diagnostic errors, and exported its diagnostic log successfully.
- `33.91 GB / 200 s` is reported as 169.55 MB/s source-package-equivalent throughput. It is derived from source package size and wall time; it is not a measurement of bytes written to storage, and decimal/binary unit details were not supplied.
- The tested device model, iOS version, app/build ID, source revision, exact output item list, diagnostic log content, and detailed extraction validation were not supplied. This result is therefore attributed to the user's report and cannot be bound to commit `a9a255efe88a5688e0d2f4a44151d100616c2535` or the current local source with certainty.
- The report establishes a successful end-to-end extraction and log-export run on one physical-device setup. It does not establish peak memory, bounded total process memory, cancellation latency/cleanup, interrupted-operation recovery, USB-C/external Files-provider behavior, low-space handling, or item-for-item parity with the desktop engine.
- Preserve the existing Phase 2 implementation as the stable source baseline while those tests are planned. No implementation was changed in response to the report.

## Phase 3 initial RecompileX planning — superseded by later device result

- Before the latest device report, RecompileX's [iOS guide](https://github.com/icbto09/RecompileX/blob/main/docs/user/IOS-PLAY.md) documented a local title folder with `eboot.bin` and `sce_sys`, followed by a separate converter/player flow. Reviewed documentation did not specify a supported PackwrightX API, URL scheme, shared container, extension, or direct app integration contract.
- The earlier plan proposed Files-mediated handoff without adding a network dependency or coupling the app to RecompileX internals. The physical-device report below now verifies that handoff and conversion for PRAGMATA, so the previous statement that conversion was untested is historical and superseded.

## Phase 3 Files-mediated RecompileX integration — user-reported physical iPhone result

- The user reports extracting the 33.91 GB PRAGMATA FPKG in 200 seconds, with `eboot.bin` and `sce_sys` successfully extracted. RxProbe accepted the extracted folder.
- RxProbe reported 830 verified compiler-cache hits and 10 misses. Native conversion and IPA packaging completed. The generated `Game.dylib` was 1,190,029,160 bytes and the IPA was 410,643,872 bytes.
- The user replaced the existing PRAGMATA game data with the PackwrightX extraction and reports reproducing startup logos, the main menu, and in-game rendering. This is a successful milestone for this title and workflow, not a claim of broad runtime/gameplay compatibility.
- This validates the Files-mediated handoff path for the reported device run. It does not imply a PackwrightX/RecompileX API, shared container, or integration code. The converter and runtime remain RecompileX responsibilities.
- Device model, iOS version, PackwrightX and RecompileX build/version identifiers, source commit, artifact hashes, and complete diagnostic logs were not supplied. No IPA, dylib, package, or game files are added to Git.
- Outstanding: item-for-item desktop extraction parity; peak and bounded memory; cancellation and interrupted-operation recovery; external USB-C/provider behavior; low-space/capacity behavior; diagnostic-log privacy inspection; and explicit offline-isolation/Airplane Mode testing. The successful Files flow does not itself verify offline isolation.
