# Architecture

## Current implementation

```text
SwiftUI file/folder importers (Files provider URLs)
  └─ security-scoped access held for each operation
       └─ Swift BackendClient (fixed-width C ABI values and UTF-8 JSON)
            └─ PackwrightXNative.framework (.NET 10 NativeAOT, ARM64)
                 └─ Packwright.Pkg.Reader.PkgPackage
                      ├─ metadata and PFS index inspection
                      └─ streaming ExtractTo with progress and cancellation
```

The native app remains SwiftUI; the desktop Avalonia target and C# processing engines remain intact. The NativeAOT project directly references `src/Packwright.Pkg` and does not add Core, Containers, UFS2, or desktop UI dependencies. The package source is the only extraction engine. Processing, diagnostic logs, and output remain local.

## C ABI version 2

`ios/NativeABI/PackwrightXNative.h` is the contract source. ABI 2 keeps the version and metadata functions, adds PFS file/directory inspection, and adds opaque extraction operation start/progress/cancel/release functions. Paths are NUL-terminated UTF-8; response buffers are caller-owned and report required capacity. JSON serialization is source-generated and capped at 64 MiB before serialization growth can exceed the cap. No managed object, Swift struct layout, or managed allocator pointer crosses the boundary.

The extraction API returns an opaque `uint64` operation ID. Native code runs the existing synchronous engine on a worker task. Swift polls a compact progress response every 250 ms; it does not receive callbacks from a managed worker thread. The operation reports state, completed/total bytes, current package-relative item, and (on error) a UI-facing message/type. Swift releases only terminal operations. Cancellation is cooperative and checked between 1 MiB reads and before writes. Exceptions are returned to the UI; persistent logging records operation names and error types only.

`PkgPackage.ExtractTo` streams into a unique sibling staging folder and only moves it into the final destination after all files pass length checks. On failure/cancel it removes staging; if removal fails, it surfaces an aggregate error instead of silently hiding the cleanup failure. The output folder must not already exist. Metadata entry extraction remains the engine's existing optional `includeMetadata` feature; this UI currently extracts the indexed PFS files.

## iOS document storage and capacity

SwiftUI uses the system importer for a package file and a folder. The destination may be chosen from Files, including an attached USB-C volume when iOS exposes it as a Files location. Swift holds security-scoped access for the source and selected folder through each operation and uses `NSFileCoordinator` for package reads and a destination-folder write held for the complete extraction. The coordinated URLs are passed to NativeAOT. A package-named child directory is created and existing destinations are rejected.

Apple's [directory-access guidance](https://developer.apple.com/documentation/uikit/providing-access-to-directories) specifies security-scoped access and coordinated file operations for locations chosen through the document picker. The application has no explicit network calls; a third-party/cloud Files provider may have its own network behavior, so offline tests should use on-device or USB storage.

Before extraction, the app checks `volumeAvailableCapacityForImportantUsage` and falls back to `volumeAvailableCapacity`. It requires indexed file bytes plus `max(5%, 128 MiB)` reserve and fails closed if capacity is unavailable. The preflight is advisory: available space can change and provider behavior can differ during extraction. Files-provider and USB-C behavior is implemented through these system APIs but remains unverified on physical storage.

The file payload path is streaming: the existing C# engine uses a 1 MiB transfer array and buffered streams instead of loading a game image into Swift or making a complete payload copy. This does not make total process memory constant: the PFS parser holds an inode/file/directory index, the bridge projects DTOs, and Swift decodes all entries. JSON is capped at 64 MiB and copies directly from the capped writer into the caller buffer; indexes over that response limit return an explicit error. Swift also holds the C output bytes and decoded values, so peak memory can exceed the 64 MiB response limit. Large-index memory is an outstanding measurement/design item.

## UI, diagnostics, and accessibility

All package metadata entries are shown; no `prefix(12)` cap remains. PFS files and directories are shown in a `List`. Extraction progress reports bytes, smoothed transfer speed, estimated remaining time, and the current package-relative item, with progress accessibility label/value and an explicit cancel action. Diagnostics can be exported through `fileExporter` to a user-selected Files destination. Logs exclude selected URLs/paths, package content, and exception messages; error details can be visible in the UI.

## Dependencies and compatibility boundaries

- `Packwright.Pkg` is the direct native project reference. Existing AOT-safe JSON source generation remains in use.
- `Packwright.Core` references `BCnEncoder.Net` and `SkiaSharp`; Containers references `ZstdSharp.Port`; UFS2 has Windows-only raw-device `kernel32.dll` imports. These are not called by this iOS path.
- `PkgPackage.Files` and `.Directories` use the existing inner PFS reader. That reader builds index structures proportional to package metadata; extracting file contents then uses the existing stream API.
- Retail header-only FIH fallback is still not connected to the native bridge. Unsupported package forms must report real backend errors.
- NativeAOT must remain the only managed deployment mode. No JIT/CoreCLR host or network requirement is added.

## Build and local artifacts

Use `~/packwrightx-build.sh` on the Mac mini. It updates only a clean `ios-development` checkout, invokes `scripts/build-ios-ipa.sh --unsigned-ipa`, and preserves resumable stages. `BACKEND_FINGERPRINT` covers NativeAOT and the complete referenced Pkg source/configuration closure; `FRAMEWORK_FINGERPRINT` adds `ios/NativeABI`; `FRONTEND_FINGERPRINT` adds SwiftUI/Xcode/export/license inputs. A SwiftUI-only edit should not invalidate NativeAOT. Local IPA, checksums, provenance, and logs stay under `~/PackwrightX-Artifacts/`; the new Phase 2 source has not yet been built to confirm this cache behavior. Do not run the launcher during static work because its normal path compiles.

The Mac mini toolchain last verified 2026-12-30: .NET SDK 10.0.405 ARM64, Xcode 27.3 build 27C47, iOS SDK 27.3, Swift 6.4.4. The prior unsigned IPA was arm64, linked the framework, and had actual app Mach-O minimum iOS 17.0. Phase 2 changes require a new user-started local build before those facts can be claimed for ABI 2.

## Future RecompileX seam

Keep a separate backend adapter/capability contract for RecompileX. The UI should depend on stable package-operation concepts and report engine capabilities, not depend on either engine's internals. Preserve offline operation and keep optional adapters from forcing network calls. No RecompileX code or dependency is present yet.

## Licensing

GPL-3.0 and upstream/third-party attribution remain in force. Keep license notices with the app and review User Product/install-information requirements before distribution. Never commit package files, credentials, signing material, or sensitive diagnostics.
