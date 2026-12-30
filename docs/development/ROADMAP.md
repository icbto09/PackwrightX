# Roadmap

## Phase 1 — Native foundation and package metadata (active)

### Complete

- Create `ios-development` from baseline `f5d7c3bd7254d04638d281331a56ea3998f55080`.
- Audit Core, Pkg, Containers, UFS2, desktop UI boundary, and project dependencies.
- Add SwiftUI app shell, versioned C ABI, .NET 10 NativeAOT shared-framework project, local persistent diagnostics, bundled license notices, and resumable single-script workflow.
- Add permanent development docs and session rules.
- Install and verify .NET 10 ARM64 SDK; complete the initial `ios-arm64` NativeAOT publish with no remaining warnings.
- Package and inspect the ARM64 framework; verify both ABI exports, system-only dependencies, and successful resume skips.
- Compile/link the Release SwiftUI app with signing disabled; verify the app imports both C exports and embeds the framework.
- Add and exercise resumable unsigned app/IPA stages without configuring signing.
- Add the local `~/packwrightx-build.sh` launcher, safe clean-tree fast-forward, backend/framework/frontend fingerprints, local artifact rotation, checksums, and provenance. The first launcher build remains a user action.
- Move the user-facing build checkout outside the protected Codex workspace to `~/Developer/PackwrightX`, preserve Git history and ignored build caches, and verify the home launcher help path.

### Outstanding, priority order

1. Select a sideloading tool and re-sign the generated unsigned IPA outside the repository. iOS cannot install this archive as-is.
2. Install on an ARM64 iPhone and parse a user-provided CNT-backed package; record memory and failure behavior.
3. Do not configure Apple signing or run the signed IPA workflow until the user explicitly authorizes those steps.
4. Decide whether to wire header-only retail FIH parsing through an AOT-safe lower-level seam.
5. Define stream/storage operation contracts and prototype bounded read/write without changing desktop behavior.
6. When the user starts the launcher, verify its first real run, archive/checksum/provenance output, and stage-resume results. The current implementation has static evidence only.

### Phase 1 completion criteria

- NativeAOT publish completes for `ios-arm64` with no unresolved compatibility warnings or suppressed diagnostics. **Complete.**
- Framework exports match the C header and have no JIT/CoreCLR dependency. **Complete.**
- Unsigned SwiftUI app links against the framework and the unsigned IPA contains the embedded arm64 framework. **Compile/package complete; directly installable signature and runtime parse remain unverified.**
- A device run parses real local package metadata, surfaces malformed input faithfully, and persists diagnostics.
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
- No Apple signing setup or signed IPA workflow until NativeAOT validates and the user explicitly authorizes those steps. Unsigned IPA packaging remains permitted.
- No game files, credentials, signing keys, or private provisioning data in Git or logs.
- No rewrite of upstream desktop processing code merely to avoid an AOT warning; investigate and document the smallest compatible seam first.
