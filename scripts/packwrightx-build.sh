#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'USAGE'
Usage: ~/packwrightx-build.sh

Fetches and fast-forwards ios-development, then runs the resumable unsigned IPA
workflow. Successful artifacts, checksums, provenance, and build logs are kept
under ~/PackwrightX-Artifacts. A dirty, ahead, or diverged checkout is left alone.
USAGE
}

if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    usage
    exit 0
fi

SCRIPT_PATH="${BASH_SOURCE[0]}"
if [[ "$SCRIPT_PATH" != /* ]]; then
    SCRIPT_PATH="$PWD/$SCRIPT_PATH"
fi
while [[ -L "$SCRIPT_PATH" ]]; do
    SCRIPT_DIR="$(cd -P "$(dirname "$SCRIPT_PATH")" >/dev/null 2>&1 && pwd)"
    LINK_TARGET="$(readlink "$SCRIPT_PATH")"
    if [[ "$LINK_TARGET" == /* ]]; then
        SCRIPT_PATH="$LINK_TARGET"
    else
        SCRIPT_PATH="$SCRIPT_DIR/$LINK_TARGET"
    fi
done
SCRIPT_DIR="$(cd -P "$(dirname "$SCRIPT_PATH")" >/dev/null 2>&1 && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." >/dev/null 2>&1 && pwd -P)"
BUILD_SCRIPT="$REPO_ROOT/scripts/build-ios-ipa.sh"
ARTIFACT_ROOT="$HOME/PackwrightX-Artifacts"
LATEST_DIR="$ARTIFACT_ROOT/Latest"
PREVIOUS_DIR="$ARTIFACT_ROOT/Previous-Builds"
LOG_DIR="$ARTIFACT_ROOT/Logs"
LOCK_DIR="$HOME/.packwrightx-build.lock"

INTERNAL_REEXEC=0
if [[ "${1:-}" == "--_internal-after-update" && $# -eq 1 ]]; then
    INTERNAL_REEXEC=1
    shift
elif [[ $# -gt 0 ]]; then
    usage >&2
    exit 2
fi

LOCK_TOKEN="${PWX_LOCK_TOKEN:-}"
STAGING_DIR=""

cleanup() {
    if [[ -n "$STAGING_DIR" && "$STAGING_DIR" == "$ARTIFACT_ROOT/.staging."* && -d "$STAGING_DIR" ]]; then
        rm -rf "$STAGING_DIR"
    fi
    if [[ -n "$LOCK_TOKEN" && -d "$LOCK_DIR" ]]; then
        local recorded_token=""
        IFS= read -r recorded_token < "$LOCK_DIR/token" || true
        if [[ "$recorded_token" == "$LOCK_TOKEN" ]]; then
            rm -rf "$LOCK_DIR"
        fi
    fi
}

on_signal() {
    exit "$1"
}

if [[ "$INTERNAL_REEXEC" -eq 1 ]]; then
    if [[ -z "$LOCK_TOKEN" || ! -d "$LOCK_DIR" ]]; then
        echo "Internal launcher state is missing; refusing to continue." >&2
        exit 2
    fi
    RECORDED_TOKEN=""
    IFS= read -r RECORDED_TOKEN < "$LOCK_DIR/token" || true
    if [[ "$RECORDED_TOKEN" != "$LOCK_TOKEN" ]]; then
        echo "Build lock ownership could not be verified; refusing to continue." >&2
        exit 2
    fi
else
    if ! mkdir "$LOCK_DIR" 2>/dev/null; then
        echo "Another PackwrightX build may be running (lock: $LOCK_DIR)." >&2
        if [[ -f "$LOCK_DIR/owner" ]]; then
            cat "$LOCK_DIR/owner" >&2
        fi
        echo "If no build is running, inspect and remove the stale lock manually." >&2
        exit 2
    fi
    LOCK_TOKEN="$$.$(date -u +%Y%m%dT%H%M%SZ).$RANDOM"
    if ! printf '%s\n' "$LOCK_TOKEN" > "$LOCK_DIR/token"; then
        rm -rf "$LOCK_DIR"
        echo "Could not initialize the build lock; refusing to continue." >&2
        exit 2
    fi
    {
        printf 'pid=%s\n' "$$"
        printf 'host=%s\n' "$(hostname)"
        printf 'started_utc=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    } > "$LOCK_DIR/owner" || {
        rm -rf "$LOCK_DIR"
        echo "Could not write build-lock owner metadata; refusing to continue." >&2
        exit 2
    }
fi

trap cleanup EXIT
trap 'on_signal 130' INT
trap 'on_signal 143' TERM
trap 'on_signal 129' HUP

if [[ ! -d "$REPO_ROOT/.git" && ! -f "$REPO_ROOT/.git" ]]; then
    echo "Resolved PackwrightX checkout has no Git metadata; refusing to build." >&2
    exit 2
fi
if [[ ! -x "$BUILD_SCRIPT" ]]; then
    echo "Required build workflow is missing or not executable: scripts/build-ios-ipa.sh" >&2
    exit 2
fi

if [[ "$INTERNAL_REEXEC" -eq 0 ]]; then
    CURRENT_BRANCH="$(git -C "$REPO_ROOT" branch --show-current)"
    if [[ "$CURRENT_BRANCH" != "ios-development" ]]; then
        echo "Expected branch ios-development; current branch is $CURRENT_BRANCH. Checkout was not changed." >&2
        exit 2
    fi
    if [[ -n "$(git -C "$REPO_ROOT" status --porcelain --untracked-files=all)" ]]; then
        echo "PackwrightX has local changes or untracked files. Inspect with git status; nothing was changed." >&2
        exit 2
    fi

    echo "==> Fetching origin/ios-development"
    if ! git -C "$REPO_ROOT" fetch origin \
        '+refs/heads/ios-development:refs/remotes/origin/ios-development'; then
        echo "Fetch failed; local checkout and artifacts were left unchanged." >&2
        exit 2
    fi
    if ! git -C "$REPO_ROOT" merge-base --is-ancestor HEAD origin/ios-development; then
        echo "Local ios-development has commits that conflict with or are ahead of origin; refusing to reset, rebase, or build." >&2
        exit 2
    fi
    if ! git -C "$REPO_ROOT" merge --ff-only origin/ios-development; then
        echo "Fast-forward failed; inspect Git state manually. No reset or stash was attempted." >&2
        exit 2
    fi

    export PWX_LOCK_TOKEN="$LOCK_TOKEN"
    exec /bin/bash "$SCRIPT_PATH" --_internal-after-update
fi

if [[ "$(git -C "$REPO_ROOT" branch --show-current)" != "ios-development" || \
      -n "$(git -C "$REPO_ROOT" status --porcelain --untracked-files=all)" ]]; then
    echo "Checkout changed during launcher handoff; refusing to build." >&2
    exit 2
fi

mkdir -p "$LATEST_DIR" "$PREVIOUS_DIR" "$LOG_DIR"
COMMIT_HASH="$(git -C "$REPO_ROOT" rev-parse HEAD)"
BUILD_TIMESTAMP="$(date -u +%Y%m%dT%H%M%SZ)"
LOG_PATH="$LOG_DIR/PackwrightX_${COMMIT_HASH}_${BUILD_TIMESTAMP}_$$.log"

echo "PackwrightX unsigned iOS build"
echo "Commit: $COMMIT_HASH"
echo "Started (UTC): $BUILD_TIMESTAMP"
echo "Build log: $LOG_PATH"
echo "==> Running resumable unsigned IPA workflow"

if ! bash "$BUILD_SCRIPT" --unsigned-ipa 2>&1 | tee "$LOG_PATH"; then
    echo "Build failed. Latest and Previous-Builds were not changed." >&2
    exit 1
fi

SOURCE_IPA="$REPO_ROOT/.build/ios-arm64/unsigned-export/PackwrightX-unsigned.ipa"
if [[ ! -s "$SOURCE_IPA" ]]; then
    echo "The build command succeeded but its unsigned IPA is missing or empty; artifacts were not rotated." >&2
    exit 1
fi
/usr/bin/unzip -tq "$SOURCE_IPA"

STAGING_DIR="$(mktemp -d "$ARTIFACT_ROOT/.staging.${BUILD_TIMESTAMP}.XXXXXX")"
ARTIFACT_NAME="PackwrightX_${COMMIT_HASH}_${BUILD_TIMESTAMP}_$$.ipa"
STAGED_IPA="$STAGING_DIR/$ARTIFACT_NAME"
STAGED_CHECKSUM="$STAGED_IPA.sha256"
STAGED_PROVENANCE="$STAGED_IPA.provenance.txt"
cp "$SOURCE_IPA" "$STAGED_IPA"
/usr/bin/unzip -tq "$STAGED_IPA"
ARTIFACT_SHA256="$(shasum -a 256 "$STAGED_IPA" | awk '{print $1}')"
printf '%s  %s\n' "$ARTIFACT_SHA256" "$ARTIFACT_NAME" > "$STAGED_CHECKSUM"
(cd "$STAGING_DIR" && shasum -a 256 -c "$(basename "$STAGED_CHECKSUM")")

read_marker() {
    local marker_name="$1"
    local marker_path="$REPO_ROOT/.build/ios-arm64/stages/$marker_name.sha256"
    if [[ ! -s "$marker_path" ]]; then
        echo "Required build provenance marker is missing: $marker_name" >&2
        return 1
    fi
    cat "$marker_path"
}

BACKEND_FINGERPRINT="$(read_marker native)"
FRAMEWORK_FINGERPRINT="$(read_marker framework)"
UNSIGNED_APP_FINGERPRINT="$(read_marker unsigned-app)"
IPA_FINGERPRINT="$(read_marker unsigned-ipa)"
if ! command -v dotnet >/dev/null 2>&1; then
    LOCAL_DOTNET_ROOT="${DOTNET_ROOT:-$HOME/.dotnet}"
    if [[ ! -x "$LOCAL_DOTNET_ROOT/dotnet" && -x "$HOME/.dotnet/dotnet" ]]; then
        LOCAL_DOTNET_ROOT="$HOME/.dotnet"
    fi
    if [[ -x "$LOCAL_DOTNET_ROOT/dotnet" ]]; then
        export DOTNET_ROOT="$LOCAL_DOTNET_ROOT"
        PATH="$LOCAL_DOTNET_ROOT:$PATH"
        export PATH
    fi
fi
if ! command -v dotnet >/dev/null 2>&1; then
    echo "Build completed, but dotnet is unavailable for provenance; artifacts were not rotated." >&2
    exit 1
fi
DOTNET_VERSION="$(dotnet --version)"
XCODE_VERSION="$(xcodebuild -version | tr '\n' ' ' | sed 's/[[:space:]]*$//')"
IOS_SDK_VERSION="$(xcrun --sdk iphoneos --show-sdk-version)"
cat > "$STAGED_PROVENANCE" <<PROVENANCE
format=packwrightx-build-provenance-v1
repository=PackwrightX
branch=ios-development
commit=$COMMIT_HASH
timestamp_utc=$BUILD_TIMESTAMP
command=bash scripts/build-ios-ipa.sh --unsigned-ipa
artifact=$ARTIFACT_NAME
sha256=$ARTIFACT_SHA256
signed=false
architecture=arm64 (verified by build workflow)
dotnet_sdk=$DOTNET_VERSION
xcode=$XCODE_VERSION
ios_sdk=$IOS_SDK_VERSION
backend_fingerprint=$BACKEND_FINGERPRINT
framework_fingerprint=$FRAMEWORK_FINGERPRINT
unsigned_app_fingerprint=$UNSIGNED_APP_FINGERPRINT
unsigned_ipa_fingerprint=$IPA_FINGERPRINT
PROVENANCE

if [[ -e "$LATEST_DIR" ]]; then
    shopt -s dotglob nullglob
    LATEST_ITEMS=("$LATEST_DIR"/*)
    shopt -u dotglob nullglob
else
    LATEST_ITEMS=()
fi

OLD_LATEST_IPA=""
PREVIOUS_PATH=""
if [[ ${#LATEST_ITEMS[@]} -eq 0 ]]; then
    if ! rmdir "$LATEST_DIR"; then
        echo "Latest changed during artifact validation; refusing to replace it." >&2
        exit 1
    fi
elif [[ ${#LATEST_ITEMS[@]} -eq 3 ]]; then
    for latest_item in "${LATEST_ITEMS[@]}"; do
        if [[ -f "$latest_item" && "$latest_item" == "$LATEST_DIR"/PackwrightX_*.ipa ]]; then
            if [[ -n "$OLD_LATEST_IPA" ]]; then
                echo "Latest contains more than one PackwrightX IPA; refusing to rotate artifacts." >&2
                exit 1
            fi
            OLD_LATEST_IPA="$latest_item"
        fi
    done
    if [[ -z "$OLD_LATEST_IPA" || ! -f "$OLD_LATEST_IPA.sha256" || ! -f "$OLD_LATEST_IPA.provenance.txt" ]]; then
        echo "Latest contains an unexpected artifact set; refusing to remove or replace its contents." >&2
        exit 1
    fi
    OLD_BASE="$(basename "$OLD_LATEST_IPA" .ipa)"
    PREVIOUS_PATH="$PREVIOUS_DIR/$OLD_BASE"
    if [[ -e "$PREVIOUS_PATH" ]]; then
        echo "Previous-Builds destination already exists; refusing to overwrite it." >&2
        exit 1
    fi
else
    echo "Latest contains an unexpected number of files; refusing to remove or replace its contents." >&2
    exit 1
fi

if [[ -n "$OLD_LATEST_IPA" ]]; then
    if ! mv "$LATEST_DIR" "$PREVIOUS_PATH"; then
        echo "Could not archive the previous successful artifact; Latest was preserved." >&2
        exit 1
    fi
fi

if [[ -e "$LATEST_DIR" ]]; then
    echo "Latest changed during artifact promotion; the previous artifact, if any, remains preserved." >&2
    exit 1
fi
if ! mv "$STAGING_DIR" "$LATEST_DIR"; then
    if [[ -n "$PREVIOUS_PATH" && -d "$PREVIOUS_PATH" ]]; then
        if [[ -e "$LATEST_DIR" ]] || ! mv "$PREVIOUS_PATH" "$LATEST_DIR"; then
            echo "Artifact promotion failed and automatic rollback failed; the previous IPA remains in $PREVIOUS_PATH." >&2
            exit 1
        fi
    else
        mkdir -p "$LATEST_DIR"
    fi
    echo "Artifact promotion failed; the previous successful artifact was restored." >&2
    exit 1
fi
STAGING_DIR=""

echo "Archived IPA: $LATEST_DIR/$ARTIFACT_NAME"
echo "SHA-256: $ARTIFACT_SHA256"
echo "Provenance: $LATEST_DIR/$ARTIFACT_NAME.provenance.txt"
if ! open "$LATEST_DIR"; then
    echo "Could not open Finder automatically; the artifact is available in $LATEST_DIR." >&2
fi
