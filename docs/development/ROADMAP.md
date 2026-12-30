# Roadmap

## Phase 1 — Native foundation and package metadata (active)

### Complete

- Create `ios-development` from baseline `f5d7c3bd7254d04638d281331a56ea3998f55080`.
- Audit Core, Pkg, Containers, UFS2, desktop UI boundary, and project dependencies.
- Add SwiftUI app shell, versioned C ABI, .NET 10 NativeAOT shared-framework project, local persistent diagnostics, bundled license notices, and resumable single-script workflow.
- Add permanent development docs and session rules.

### Outstanding, priority order

1. **Toolchain preflight complete:** .NET SDK `10.0.405` is installed and verified ARM64. After explicit authorization, publish native-only and resolve all AOT/trim warnings.
2. Type-check/link the Swift module and validate framework ARM64 exports/load commands.
3. After NativeAOT/backend validation, configure signing identity/team and bundle ID; obtain approval for full IPA archive/export.
4. Install on a device and parse supplied local CNT-backed PKG metadata; record memory and failure behavior.
5. Decide whether to wire header-only retail FIH parsing through an AOT-safe lower-level seam.
6. Define stream/storage operation contracts and prototype bounded read/write without changing desktop behavior.

### Phase 1 completion criteria

- NativeAOT publish completes for `ios-arm64` with no unresolved compatibility warnings or suppressed diagnostics.
- Framework exports match the C header and links/embeds in a signed ARM64 IPA with no JIT/runtime dependency.
- A device run parses real local package metadata, surfaces malformed input faithfully, and persists diagnostics.
- Desktop source/build behavior remains unchanged; license notices and source provenance are preserved.
- Build steps, output identifiers, blockers, and evidence are current in this directory.

## Phase 2 — Package inspection and streaming workflows

- Broaden metadata and details coverage after Phase 1 AOT evidence.
- Add opaque operation handles, streaming source/destination access, progress polling, cancellation, and cleanup.
- Validate external file-provider URLs and app sandbox/storage limits.
- Completion requires large-file/device testing, recoverable cancellation, and no hidden full-file copies or file-handle leaks.

## Phase 3 — RecompileX adapter

- Specify backend capability and operation contracts first.
- Implement a separate adapter without coupling SwiftUI to Packwright or RecompileX internals.
- Preserve local-only processing and selectable engine behavior where capabilities overlap.
- Completion requires independently verified backend behavior, diagnostics, and compatibility with the app's stable ABI.

## Phase 4 — Release readiness

- Complete GPLv3 source/install-information review for the selected IPA distribution method.
- Establish reproducible signing/export instructions without committing credentials.
- Complete device regression, memory, error, and supported-file coverage; document supported limits.
- No release claim until required device and licensing checks have evidence.

## Non-goals until separately approved

- No CI or full application build without explicit user approval.
- No Apple signing setup or full IPA compilation until the NativeAOT backend validates.
- No game files, credentials, signing keys, or private provisioning data in Git or logs.
- No rewrite of upstream desktop processing code merely to avoid an AOT warning; investigate and document the smallest compatible seam first.
