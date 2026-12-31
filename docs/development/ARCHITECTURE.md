# Architecture

## Current implementation

```text
SwiftUI Files importers (package and destination folder)
  └─ security-scoped access plus NSFileCoordinator
       └─ Swift BackendClient (fixed-width C ABI and UTF-8 JSON)
            └─ PackwrightXNative.framework (.NET 10 NativeAOT, ARM64)
                 └─ Packwright.Pkg.Reader.PkgPackage
                      ├─ CNT metadata and PFS index
                      └─ ExtractTo (streaming payload, metadata, progress, cancellation)
```

The native UI is SwiftUI. The desktop Avalonia app and existing C# processing engines remain in place. The NativeAOT project directly references `src/Packwright.Pkg`; it does not add Core, Containers, UFS2, or desktop UI dependencies. Processing, output, and diagnostics are local. No networking or JIT/CoreCLR runtime is introduced.

## C ABI version 3

`ios/NativeABI/PackwrightXNative.h` is the contract source. ABI 3 retains metadata inspection and adds PFS inspection, extraction start/progress/cancel/release, and a bounded native wait for terminal state. All paths are NUL-terminated UTF-8. Swift owns output buffers and passes fixed-width values; no managed object, Swift struct layout, or managed allocation crosses the interface.

JSON uses the source-generated `JsonTypeInfo<T>` overload with `Utf8JsonWriter` over a capped `IBufferWriter<byte>`. Native serialization stops at 64 MiB. The two-call capacity contract reserializes a response; Swift retries sizing and decoding at most four times when the response grew, lacked a terminator, or failed decoding. A response beyond the cap is an explicit error. The cap limits the native response but not total process memory: parser indexes, DTOs, Swift `Data`, and decoded arrays add memory.

The native extraction operation runs the existing synchronous package engine on a worker task. Swift reads progress every 250 ms and shows state, bytes, current package-relative item, smoothed speed, and ETA. Polling is guarded by a five-minute no-observable-progress limit and a 24-hour total limit. On a watchdog or polling error, Swift requests cancellation and waits through `pwx_pkg_extract_wait_terminal`; that native wait blocks for at most 30 seconds per call and does not serialize progress JSON. The destination-folder coordination and source/destination security scopes stay active until the native operation terminates. If underlying I/O cannot return, the terminal wait can remain active; releasing the scopes earlier could revoke access while C# is still using the URLs. This liveness edge needs device testing.

## Extraction completeness and filesystem safety

The app calls `PkgPackage.ExtractTo(..., includeMetadata: true)`, the same optional metadata mode used by desktop `Ps5PackageExtraction`. The C# engine writes the indexed PFS files and all indexed PFS directories, including empty directories, then writes non-container metadata entries under `sce_sys/` using the existing entry-name mapping and default passcode behavior. It creates `sce_sys` in metadata mode. The resulting package-named folder has the title content at its root: for a package that contains them, `eboot.bin` is at the root and metadata is under `sce_sys`, without an extra app wrapper directory. This matches the folder shape described by RecompileX's [iOS play guide](https://github.com/icbto09/RecompileX/blob/main/docs/user/IOS-PLAY.md); the user reports RxProbe accepted this layout for PRAGMATA. Broader item-for-item parity is not established. Extraction does not synthesize missing title files.

The final destination must not exist. A per-destination `CreateNew`/delete-on-close lock prevents competing operations without opening or deleting a pre-existing lock file; a stale lock that survives process exit fails closed. Each extraction uses a sibling staging folder named with a GUID and a marker containing the same GUID. On a later extraction to the same destination, recovery deletes only a non-symlink sibling directory whose name is an exact staging prefix plus GUID and whose regular marker matches; unmarked folders are left for manual inspection. Exceptions and cancellation remove the current stage, and a cleanup failure is surfaced alongside the original error. A process crash can leave an unmarked orphan in the very small interval before marker creation or after marker removal before publish; recovery intentionally does not guess ownership of unmarked data.

The user reports a physical-device RecompileX handoff run verified `eboot.bin` and `sce_sys` in the extracted output and RxProbe accepted the folder. This confirms the handoff folder's required top-level components for this PRAGMATA package; it is not item-for-item parity evidence for all packages or formats.

Every PFS file, PFS directory, and metadata target passes through `Path.GetFullPath` and `Path.GetRelativePath` containment checks before creation. This respects the host filesystem's path comparison behavior and rejects traversal outside the stage. The stage is created new and populated only with regular files/directories, so archive-provided symlinks are not followed. Payload reads use a 1 MiB transfer array, with cancellation checks around each read/write cycle. Metadata entries still use the existing `ReadEntry` byte-array API one entry at a time; this can temporarily allocate an individual metadata entry and is not a whole-process constant-memory guarantee.

## iOS document storage and capacity

The system file importer selects a package and a destination folder exposed by Files, including an attached USB-C volume when iOS makes it available. The app holds security-scoped access for both URLs through the full native operation. `NSFileCoordinator` wraps package reads and holds a coordinated destination-folder write until the native worker is terminal. Apple documents security-scoped access and coordinated operations for picked directories in its [directory-access guidance](https://developer.apple.com/documentation/uikit/providing-access-to-directories). Cloud providers may perform their own network activity; PackwrightX itself has no network requirement.

Capacity preflight includes PFS and exported metadata sizes plus `max(5%, 128 MiB)` reserve. It uses `volumeAvailableCapacityForImportantUsage` and falls back to `volumeAvailableCapacity`; unavailable capacity fails closed. Capacity can change after preflight, so the check is advisory. External provider and USB-C behavior are not yet device-verified.

## UI, diagnostics, and accessibility

All metadata entries are displayed; there is no twelve-entry truncation. PFS paths appear in a lazy `List`. Extraction exposes progress, speed, ETA, current path, and cancellation with accessibility labels/value and ordinary accessible status text. Diagnostic export uses the persistent path-free logger and the system file exporter. Persisted logs contain stable operation labels and error types only; selected URLs/paths, package contents, and localized exception messages are excluded. Detailed error text may appear in the UI.

## Dependencies and compatibility boundaries

- `Packwright.Pkg` is the direct native project reference. Existing NativeAOT source-generated JSON stays in use.
- `Packwright.Core` references `BCnEncoder.Net` and `SkiaSharp`; Containers references `ZstdSharp.Port`; UFS2 has Windows-only `kernel32.dll` raw-device calls. These are outside the iOS call path.
- PFS index structures scale with package metadata. PFS payload extraction uses streams and bounded chunks.
- Header-only retail FIH fallback is not connected. Real parser/AOT errors must remain visible.
- Historical complete binary inspection below is ABI 1 evidence. The user reports ABI 3 NativeAOT compilation and framework packaging passed at `669dba47e4941b07ee51b52fdb342d10b63499b1`; that attempt then failed in SwiftUI on an unsupported accessibility modifier, which was removed in source. The user later reports a successful physical-device extraction and RecompileX conversion workflow, confirming that a working app was available, but did not identify its app/build ID or source revision. Exact build symbols, Mach-O details, and current-source-to-device-build mapping remain unrecorded.
- The user-reported Phase 2 extraction completed a 33.91 GB PRAGMATA FPKG in 200 seconds, creating an output folder with 17 top-level items in Files; diagnostic export succeeded and no errors were recorded. `169.55 MB/s` is calculated from package size and elapsed time as source-package-equivalent throughput, not measured destination write speed. This result does not by itself establish exact desktop extraction parity, bounded peak memory, cancellation/recovery, or external-provider behavior.

## Build, caches, and artifacts

Run `~/packwrightx-build.sh` on the Mac mini. It fetches/fast-forwards only a clean `ios-development` checkout and reuses `scripts/build-ios-ipa.sh --unsigned-ipa`. NativeAOT/backend, framework, and frontend fingerprints are separated so SwiftUI-only changes do not invalidate NativeAOT. Archives, checksums, provenance, and logs remain local in `~/PackwrightX-Artifacts/{Latest,Previous-Builds,Logs}`. No build script, launcher, cache, signing setup, or artifact path was changed in this hardening work. Do not run the launcher from Codex; it compiles.

Last verified Mac toolchain is from 2026-12-30: .NET SDK 10.0.405 ARM64, Xcode 27.3 build 27C47, iOS SDK 27.3, Swift 6.4.4. The historical unsigned app was arm64, linked the framework, and had actual app Mach-O minimum iOS 17.0. The first Phase 2 user build reports NativeAOT and framework packaging success, then a Swift compile failure on `.accessibilityLiveRegion(.polite)`. The modifier was removed; the user later reported successful physical-device use through PackwrightX extraction and RecompileX conversion. The exact tested build identifier, ABI symbol inspection, and current-source-to-device-build mapping were not supplied.

## Phase 3 outcome — Files-mediated RecompileX integration

The user reports successful physical-iPhone use of the documented Files-mediated workflow: PackwrightX extracted the PRAGMATA package; the output included `eboot.bin` and `sce_sys`; RxProbe accepted the folder; RecompileX completed native conversion and IPA packaging; the extracted output replaced existing PRAGMATA game data; and the app reproduced startup logos, the main menu, and in-game rendering. The user reports 830 verified compiler-cache hits and 10 misses, a 1,190,029,160-byte `Game.dylib`, and a 410,643,872-byte IPA.

This confirms the Files-based folder handoff for this reported PRAGMATA path. PackwrightX did not gain an API, shared-container integration, RecompileX dependency, or direct launch mechanism. Conversion and runtime remain RecompileX responsibilities. The generated IPA and game data stay local and are not in Git. Device model, OS, source/build identity, artifact hash, and detailed logs were not provided. Offline isolation was not tested; Files-mediated operation alone does not establish Airplane Mode behavior.

## Licensing

GPL-3.0 and upstream/third-party attribution remain in force. Keep license notices with the app and review distribution/install-information obligations before distribution. Never commit packages, credentials, signing material, user data, or sensitive diagnostics.
