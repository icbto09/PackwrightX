#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
NATIVE_PROJECT="$ROOT/native/PackwrightX.NativeAOT/PackwrightX.NativeAOT.csproj"
IOS_PROJECT="$ROOT/ios/PackwrightX.xcodeproj"
FRAMEWORK="$ROOT/ios/Frameworks/PackwrightXNative.framework"
NATIVE_DYLIB="$ROOT/native/PackwrightX.NativeAOT/bin/Release/net10.0/ios-arm64/publish/PackwrightXNative.dylib"
BUILD_DIR="$ROOT/.build/ios-arm64"
ARCHIVE_PATH="$BUILD_DIR/PackwrightX.xcarchive"
EXPORT_DIR="$BUILD_DIR/export"
MARKER_DIR="$BUILD_DIR/stages"
LOG_DIR="$BUILD_DIR/logs"

usage() {
    cat <<'USAGE'
Usage: scripts/build-ios-ipa.sh [--resume|--force] [--native-only]

Builds the NativeAOT iOS framework, archives the SwiftUI app, and exports a development IPA.
The default resumes stages whose inputs and outputs still match the current source fingerprint.
--native-only stops after the NativeAOT framework stage and does not require signing credentials.

Required environment:
  DEVELOPMENT_TEAM   Apple Developer team identifier for signing and IPA export.

Optional environment:
  BUNDLE_ID           App bundle identifier (default: org.packwrightx.ios).
USAGE
}

FORCE=0
NATIVE_ONLY=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        --resume) ;;
        --force) FORCE=1 ;;
        --native-only) NATIVE_ONLY=1 ;;
        --help|-h) usage; exit 0 ;;
        *) usage >&2; exit 2 ;;
    esac
    shift
done

BUNDLE_ID="${BUNDLE_ID:-org.packwrightx.ios}"
if [[ "$NATIVE_ONLY" -eq 0 && -z "${DEVELOPMENT_TEAM:-}" ]]; then
    echo "Set DEVELOPMENT_TEAM to the Apple Developer team used to sign the development IPA." >&2
    exit 2
fi
if [[ ! "$BUNDLE_ID" =~ ^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$ ]]; then
    echo "BUNDLE_ID must be a dotted Apple bundle identifier." >&2
    exit 2
fi

if ! command -v dotnet >/dev/null 2>&1; then
    USER_DOTNET_ROOT="${DOTNET_ROOT:-$HOME/.dotnet}"
    if [[ ! -x "$USER_DOTNET_ROOT/dotnet" && -x "$HOME/.dotnet/dotnet" ]]; then
        USER_DOTNET_ROOT="$HOME/.dotnet"
    fi
    if [[ -x "$USER_DOTNET_ROOT/dotnet" ]]; then
        export DOTNET_ROOT="$USER_DOTNET_ROOT"
        PATH="$USER_DOTNET_ROOT:$PATH"
        export PATH
    fi
fi

command -v dotnet >/dev/null 2>&1 || { echo ".NET 10 SDK is required but dotnet was not found." >&2; exit 2; }
command -v xcodebuild >/dev/null 2>&1 || { echo "Xcode command line tools are required but xcodebuild was not found." >&2; exit 2; }
command -v install_name_tool >/dev/null 2>&1 || { echo "Xcode install_name_tool was not found." >&2; exit 2; }
SDK_VERSION="$(xcrun --sdk iphoneos --show-sdk-version)"
DOTNET_VERSION="$(dotnet --version)"
case "$DOTNET_VERSION" in
    10.*) ;;
    *) echo "The build requires a .NET 10 SDK; found $DOTNET_VERSION." >&2; exit 2 ;;
esac

mkdir -p "$MARKER_DIR" "$LOG_DIR"

source_fingerprint() {
    {
        find \
            "$ROOT/native/PackwrightX.NativeAOT" \
            "$ROOT/src/Packwright.Pkg" \
            "$ROOT/ios/PackwrightX" \
            "$ROOT/ios/NativeABI" \
            "$ROOT/ios/PackwrightX.xcodeproj" \
            "$ROOT/ios/ExportOptions.plist" \
            "$ROOT/scripts/build-ios-ipa.sh" \
            "$ROOT/LICENSE" \
            "$ROOT/THIRD_PARTY_NOTICES.md" \
            \( -type d \( \
                -name .git -o -name bin -o -name obj -o -name .build \
                -o -name DerivedData -o -name xcuserdata -o -name project.xcworkspace \
                -o -name publish -o -name artifacts -o -name out \
                -o -name '*.xcarchive' -o -name '*.app' -o -name '*.framework' \
                -o -name '*.dSYM' \
            \) -prune \) -o \
            \( -type f \
                ! -name '*.ipa' ! -name '*.dylib' ! -name '*.a' ! -name '*.o' \
                ! -name '*.d' ! -name '*.dll' ! -name '*.pdb' ! -name '*.class' \
                -print \) \
            | LC_ALL=C sort \
            | while IFS= read -r source_file; do shasum -a 256 "$source_file"; done
        printf 'dotnet=%s\nxcode=%s\nios-sdk=%s\n' \
            "$DOTNET_VERSION" "$(xcodebuild -version | tr '\n' ' ')" "$SDK_VERSION"
    } | shasum -a 256 | awk '{print $1}'
}

NATIVE_FINGERPRINT="$(source_fingerprint)"
APP_FINGERPRINT="$(printf '%s\nteam=%s\nbundle=%s\n' "$NATIVE_FINGERPRINT" "${DEVELOPMENT_TEAM:-}" "$BUNDLE_ID" | shasum -a 256 | awk '{print $1}')"

stage_is_current() {
    local stage_name="$1"
    local output_path="$2"
    local expected_fingerprint="$3"
    local marker="$MARKER_DIR/$stage_name.sha256"
    [[ "$FORCE" -eq 0 && -e "$output_path" && -f "$marker" && "$(cat "$marker")" == "$expected_fingerprint" ]]
}

run_logged() {
    local stage_name="$1"
    local expected_fingerprint="$2"
    shift 2
    echo "==> $stage_name"
    "$@" 2>&1 | tee "$LOG_DIR/$stage_name.log"
    printf '%s\n' "$expected_fingerprint" > "$MARKER_DIR/$stage_name.sha256"
}

if stage_is_current native "$NATIVE_DYLIB" "$NATIVE_FINGERPRINT"; then
    echo "Skipping NativeAOT publish (current artifact found)."
else
    run_logged native "$NATIVE_FINGERPRINT" dotnet publish "$NATIVE_PROJECT" \
        --configuration Release \
        --runtime ios-arm64 \
        --self-contained true \
        -p:PublishAot=true \
        -p:PublishAotUsingRuntimePack=true
fi

if [[ ! -f "$NATIVE_DYLIB" ]]; then
    echo "NativeAOT publish did not produce $NATIVE_DYLIB" >&2
    exit 1
fi

if stage_is_current framework "$FRAMEWORK/PackwrightXNative" "$NATIVE_FINGERPRINT"; then
    echo "Skipping framework packaging (current artifact found)."
else
    rm -rf "$FRAMEWORK"
    mkdir -p "$FRAMEWORK/Headers" "$FRAMEWORK/Modules"
    cp "$NATIVE_DYLIB" "$FRAMEWORK/PackwrightXNative"
    cp "$ROOT/ios/NativeABI/PackwrightXNative.h" "$FRAMEWORK/Headers/PackwrightXNative.h"
    cp "$ROOT/ios/NativeABI/module.modulemap" "$FRAMEWORK/Modules/module.modulemap"
    cp "$ROOT/ios/NativeABI/Info.plist" "$FRAMEWORK/Info.plist"
    install_name_tool -rpath @executable_path @executable_path/Frameworks "$FRAMEWORK/PackwrightXNative"
    install_name_tool -id @rpath/PackwrightXNative.framework/PackwrightXNative "$FRAMEWORK/PackwrightXNative"
    xcrun lipo -verify_arch arm64 "$FRAMEWORK/PackwrightXNative"
    printf '%s\n' "$NATIVE_FINGERPRINT" > "$MARKER_DIR/framework.sha256"
fi

if [[ "$NATIVE_ONLY" -eq 1 ]]; then
    echo "NativeAOT framework ready: $FRAMEWORK"
    exit 0
fi

if stage_is_current archive "$ARCHIVE_PATH/Info.plist" "$APP_FINGERPRINT"; then
    echo "Skipping Xcode archive (current archive found)."
else
    rm -rf "$ARCHIVE_PATH"
    run_logged archive "$APP_FINGERPRINT" xcodebuild \
        -project "$IOS_PROJECT" \
        -scheme PackwrightX \
        -configuration Release \
        -destination 'generic/platform=iOS' \
        -derivedDataPath "$BUILD_DIR/DerivedData" \
        -archivePath "$ARCHIVE_PATH" \
        -allowProvisioningUpdates \
        DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" \
        PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID" \
        archive
fi

IPA_PATH="$(find "$EXPORT_DIR" -maxdepth 1 -type f -name '*.ipa' -print -quit 2>/dev/null || true)"
if [[ -n "$IPA_PATH" ]] && stage_is_current ipa "$IPA_PATH" "$APP_FINGERPRINT"; then
    echo "Skipping IPA export (current artifact found)."
else
    rm -rf "$EXPORT_DIR"
    mkdir -p "$EXPORT_DIR"
    run_logged export "$APP_FINGERPRINT" xcodebuild \
        -exportArchive \
        -archivePath "$ARCHIVE_PATH" \
        -exportPath "$EXPORT_DIR" \
        -exportOptionsPlist "$ROOT/ios/ExportOptions.plist" \
        -allowProvisioningUpdates
    IPA_PATH="$(find "$EXPORT_DIR" -maxdepth 1 -type f -name '*.ipa' -print -quit)"
    if [[ -z "$IPA_PATH" ]]; then
        echo "Xcode export completed without producing an IPA." >&2
        exit 1
    fi
    printf '%s\n' "$APP_FINGERPRINT" > "$MARKER_DIR/ipa.sha256"
fi

echo "IPA ready: $IPA_PATH"
