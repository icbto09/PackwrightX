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

## Build, CI, and data handling

- Do not start CI, `dotnet publish`, Xcode builds/archives, IPA export, or other full application builds without explicit user approval.
- Preserve the single-script macOS IPA workflow in `scripts/build-ios-ipa.sh`; document changes to it.
- Use `[skip ci]` in every commit message.
- Never commit game files, package samples, user data, credentials, provisioning profiles, signing keys, or sensitive diagnostic output. Keep package processing local.
- Preserve the existing desktop functionality, GPL-3.0 terms, and upstream/third-party attribution.
- Keep NativeAOT compatibility errors and warnings visible. Do not suppress or fabricate compatibility results.
- Verify the installed Mac toolchain before recommending toolchain changes.

## Architecture direction

Keep the user interface native SwiftUI, reuse the existing C# processing engines, and expose them through a narrow versioned C ABI backed by .NET 10 NativeAOT. Preserve ARM64/no-JIT IPA packaging and entirely local processing. Keep future streaming extraction, storage access, cancellation, progress, and RecompileX integration behind explicit interfaces documented in `ARCHITECTURE.md`.
