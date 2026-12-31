# PackwrightX development rules

These rules apply to every development session in this repository.

## Required documentation

Before finishing any meaningful code change, test, build, or technical discovery, update the relevant files under `docs/development/` in the same work session:

- `STATUS.md`: concise current phase, work, blockers, readiness, next steps.
- `CHANGELOG.md`: chronological change record with affected paths, rationale, validation, and the commit that introduced the change. If a commit's own ID is not yet known while writing its contents, record the ID in the next documentation update; never invent or guess it.
- `ARCHITECTURE.md`: current implemented design and planned integration seams.
- `FINDINGS.md`: verified discoveries, assumptions, failed approaches, and causes.
- `TESTING.md`: exact build/test/device evidence and failures. Mark work unrun as unrun.
- `ROADMAP.md`: phases, priorities, and completion criteria.
- `HANDOFF.md`: self-contained continuation context.

Keep verified results, assumptions, and untested work distinct. Include exact commit hashes and build identifiers when available. Preserve detailed evidence in the supporting files and keep `STATUS.md` short. Update documentation alongside changes, not as an afterthought in a later phase.

- Diagnostic logs must not persist selected file URLs/paths, exception messages, package contents, or other user data. Log stable operation names and error types only; detailed errors may be shown in the UI without copying them to persistent diagnostics.
- For iOS Files/document-provider URLs, hold security-scoped access for the complete operation and use coordinated file reads/writes where the provider requires it. Do not describe USB-C/File Provider support as verified until a physical-device test records the device, iOS version, destination, and outcome.
- Keep extraction payload transfers bounded and cancellable. Record separately any memory that scales with package filesystem indexes, DTO projection, or decoded UI metadata; do not claim whole-process constant memory without measurements.
- Resumable build fingerprints must hash the complete source and project input closure for each build stage, including referenced backend project sources, while pruning generated directories (`bin`, `obj`, `.build`, `DerivedData`, and equivalent output folders) and excluding generated binaries.

## Build, CI, and data handling

- Do not start CI, `dotnet publish`, Xcode builds/archives, IPA export, or other full application builds without explicit user approval.
- Do not configure Apple signing or run the full IPA workflow until the NativeAOT backend has been validated and the user explicitly authorizes those steps.
- Unsigned IPA mode must explicitly disable code signing and must be documented as requiring a sideloading signer before iOS installation; never describe the unsigned archive as directly installable.
- Preserve the single-script macOS IPA workflow in `scripts/build-ios-ipa.sh`; document changes to it.
- Preserve the local `~/packwrightx-build.sh` launcher contract: clean worktree, `ios-development` only, fetch and fast-forward only, no reset/stash/rebase, one concurrent launcher, and `--unsigned-ipa` only. Keep artifacts local under `~/PackwrightX-Artifacts/`, rotate only after a successful validated package, and never upload or commit them.
- Keep NativeAOT, framework, and frontend fingerprints separated so SwiftUI-only changes do not invalidate NativeAOT. When adding backend project references or shared build configuration, update the complete backend input closure and document the change.
- Do not run the local launcher to validate it: its normal path starts compilation. Static checks and its early `--help` path are safe; a real build requires the user's build authorization.
- Install the user-facing launcher against a checkout outside protected Codex workspace directories (the Mac mini build checkout is `~/Developer/PackwrightX`). Do not respond to a path-access failure by granting broad Full Disk Access or weakening ACLs; relocate the checkout and preserve its ignored build caches instead.
- Use `[skip ci]` in every commit message.
- Never commit game files, package samples, user data, credentials, provisioning profiles, signing keys, or sensitive diagnostic output. Keep package processing local.
- Preserve the existing desktop functionality, GPL-3.0 terms, and upstream/third-party attribution.
- Keep NativeAOT compatibility errors and warnings visible. Do not suppress or fabricate compatibility results.
- Verify the installed Mac toolchain before recommending toolchain changes.

## Architecture direction

Keep the user interface native SwiftUI, reuse the existing C# processing engines, and expose them through a narrow versioned C ABI backed by .NET 10 NativeAOT. Preserve ARM64/no-JIT IPA packaging and entirely local processing. Keep future streaming extraction, storage access, cancellation, progress, and RecompileX integration behind explicit interfaces documented in `ARCHITECTURE.md`.
