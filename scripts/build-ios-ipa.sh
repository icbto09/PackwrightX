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
UNSIGNED_DERIVED_DATA="$BUILD_DIR/UnsignedDerivedData"
UNSIGNED_APP="$UNSIGNED_DERIVED_DATA/Build/Products/Release-iphoneos/PackwrightX.app"
UNSIGNED_EXPORT_DIR="$BUILD_DIR/unsigned-export"
UNSIGNED_IPA_PATH="$UNSIGNED_EXPORT_DIR/PackwrightX-unsigned.ipa"
UNSIGNED_PACKAGE_DIR="$BUILD_DIR/unsigned-package"
MARKER_DIR="$BUILD_DIR/stages"
LOG_DIR="$BUILD_DIR/logs"

usage() {
    cat <<'USAGE'
Usage: scripts/build-ios-ipa.sh [--resume|--force] [--native-only|--unsigned-app-only|--unsigned-ipa]

Builds the NativeAOT iOS framework and SwiftUI app; optionally packages an IPA.
The default resumes stages whose inputs and outputs still match the current source fingerprint.
--native-only stops after the NativeAOT framework stage and does not require signing credentials.
--unsigned-app-only compiles and links the ARM64 app with code signing disabled.
--unsigned-ipa compiles the unsigned app and packages Payload/PackwrightX.app as an unsigned IPA.
             A sideloading tool must sign the app before iOS can install it.

Required environment:
  DEVELOPMENT_TEAM   Apple Developer team identifier for the signed IPA workflow only.

Optional environment:
  BUNDLE_ID           App bundle identifier (default: org.packwrightx.ios).
USAGE
}

FORCE=0
NATIVE_ONLY=0
UNSIGNED_APP_ONLY=0
UNSIGNED_IPA=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        --resume) ;;
        --force) FORCE=1 ;;
        --native-only) NATIVE_ONLY=1 ;;
        --unsigned-app-only) UNSIGNED_APP_ONLY=1 ;;
        --unsigned-ipa) UNSIGNED_IPA=1 ;;
        --help|-h) usage; exit 0 ;;
        *) usage >&2; exit 2 ;;
    esac
    shift
done

if [[ ( "$NATIVE_ONLY" -eq 1 && ( "$UNSIGNED_APP_ONLY" -eq 1 || "$UNSIGNED_IPA" -eq 1 ) ) || ( "$UNSIGNED_APP_ONLY" -eq 1 && "$UNSIGNED_IPA" -eq 1 ) ]]; then
    echo "Choose only one build mode: --native-only, --unsigned-app-only, or --unsigned-ipa." >&2
    exit 2
fi

BUNDLE_ID="${BUNDLE_ID:-org.packwrightx.ios}"
if [[ "$NATIVE_ONLY" -eq 0 && "$UNSIGNED_APP_ONLY" -eq 0 && "$UNSIGNED_IPA" -eq 0 && -z "${DEVELOPMENT_TEAM:-}" ]]; then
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

fingerprint_tree() {
    local source_file
    local -a input_paths=("$@")
    {
        find "${input_paths[@]}" \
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
            | while IFS= read -r source_file; do
                printf '%s  ' "${source_file#"$ROOT"/}"
                shasum -a 256 "$source_file" | awk '{print $1}'
            done
    } | shasum -a 256 | awk '{print $1}'
}

BACKEND_INPUTS=(
    "$ROOT/native/PackwrightX.NativeAOT"
    "$ROOT/src/Packwright.Pkg"
    "$ROOT/scripts/build-ios-ipa.sh"
)
for shared_build_file in Directory.Build.props Directory.Build.targets Directory.Packages.props global.json NuGet.Config; do
    if [[ -f "$ROOT/$shared_build_file" ]]; then
        BACKEND_INPUTS+=("$ROOT/$shared_build_file")
    fi
done
TOOLCHAIN_FINGERPRINT="$(printf 'dotnet=%s\nxcode=%s\nios-sdk=%s\n' \
    "$DOTNET_VERSION" "$(xcodebuild -version | tr '\n' ' ')" "$SDK_VERSION" \
    | shasum -a 256 | awk '{print $1}')"
BACKEND_FINGERPRINT="$(printf '%s\n%s\n' \
    "$(fingerprint_tree "${BACKEND_INPUTS[@]}")" "$TOOLCHAIN_FINGERPRINT" \
    | shasum -a 256 | awk '{print $1}')"
FRAMEWORK_FINGERPRINT="$(printf '%s\n%s\n' \
    "$BACKEND_FINGERPRINT" "$(fingerprint_tree "$ROOT/ios/NativeABI")" \
    | shasum -a 256 | awk '{print $1}')"
FRONTEND_FINGERPRINT="$(printf '%s\n%s\n' \
    "$FRAMEWORK_FINGERPRINT" \
    "$(fingerprint_tree "$ROOT/ios/PackwrightX" "$ROOT/ios/PackwrightX.xcodeproj" \
        "$ROOT/ios/ExportOptions.plist" "$ROOT/LICENSE" "$ROOT/THIRD_PARTY_NOTICES.md")" \
    | shasum -a 256 | awk '{print $1}')"
APP_FINGERPRINT="$(printf '%s\nteam=%s\nbundle=%s\n' "$FRONTEND_FINGERPRINT" "${DEVELOPMENT_TEAM:-}" "$BUNDLE_ID" | shasum -a 256 | awk '{print $1}')"
UNSIGNED_FINGERPRINT="$(printf '%s\nmode=unsigned\nbundle=%s\n' "$FRONTEND_FINGERPRINT" "$BUNDLE_ID" | shasum -a 256 | awk '{print $1}')"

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

verify_unsigned_app() {
    local app_info="$UNSIGNED_APP/Info.plist"
    local app_executable_name
    [[ -f "$app_info" ]] || { echo "Unsigned app product is missing $app_info" >&2; return 1; }
    app_executable_name="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$app_info")"
    local app_executable="$UNSIGNED_APP/$app_executable_name"
    local framework_binary="$UNSIGNED_APP/Frameworks/PackwrightXNative.framework/PackwrightXNative"
    [[ -f "$app_executable" ]] || { echo "Unsigned app executable is missing: $app_executable" >&2; return 1; }
    [[ -f "$framework_binary" ]] || { echo "Embedded NativeAOT framework is missing: $framework_binary" >&2; return 1; }
    [[ ! -d "$UNSIGNED_APP/_CodeSignature" && ! -d "$UNSIGNED_APP/Frameworks/PackwrightXNative.framework/_CodeSignature" ]] || {
        echo "Unsigned build unexpectedly contains a code signature." >&2
        return 1
    }

    xcrun lipo -verify_arch arm64 "$app_executable"
    xcrun lipo -verify_arch arm64 "$framework_binary"
    {
        echo "==> App executable Mach-O build version"
        xcrun vtool -show-build "$app_executable"
        echo "==> Native framework Mach-O build version"
        xcrun vtool -show-build "$framework_binary"
    } | tee "$LOG_DIR/unsigned-app-macho.log"
}

if stage_is_current native "$NATIVE_DYLIB" "$BACKEND_FINGERPRINT"; then
    echo "Skipping NativeAOT publish (current artifact found)."
else
    run_logged native "$BACKEND_FINGERPRINT" dotnet publish "$NATIVE_PROJECT" \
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

if stage_is_current framework "$FRAMEWORK/PackwrightXNative" "$FRAMEWORK_FINGERPRINT"; then
    echo "Skipping framework packaging (current artifact found)."
else
    rm -rf "$FRAMEWORK"
    mkdir -p "$FRAMEWORK/Headers" "$FRAMEWORK/Modules"
    cp "$NATIVE_DYLIB" "$FRAMEWORK/PackwrightXNative"
    cp "$ROOT/ios/NativeABI/PackwrightXNative.h" "$FRAMEWORK/Headers/PackwrightXNative.h"
    cp "$ROOT/ios/NativeABI/module.modulemap" "$FRAMEWORK/Modules/module.modulemap"
    cp "$ROOT/ios/NativeABI/Info.plist" "$FRAMEWORK/Info.plist"
    install_name_tool -id @rpath/PackwrightXNative.framework/PackwrightXNative "$FRAMEWORK/PackwrightXNative"
    xcrun lipo -verify_arch arm64 "$FRAMEWORK/PackwrightXNative"
    printf '%s\n' "$FRAMEWORK_FINGERPRINT" > "$MARKER_DIR/framework.sha256"
fi

if [[ "$NATIVE_ONLY" -eq 1 ]]; then
    echo "NativeAOT framework ready: $FRAMEWORK"
    exit 0
fi

if [[ "$UNSIGNED_APP_ONLY" -eq 1 || "$UNSIGNED_IPA" -eq 1 ]]; then
    if stage_is_current unsigned-app "$UNSIGNED_APP/Info.plist" "$UNSIGNED_FINGERPRINT"; then
        echo "Skipping unsigned Xcode app build (current app found)."
    else
        rm -rf "$UNSIGNED_DERIVED_DATA"
        run_logged unsigned-app "$UNSIGNED_FINGERPRINT" xcodebuild \
            -project "$IOS_PROJECT" \
            -scheme PackwrightX \
            -configuration Release \
            -destination 'generic/platform=iOS' \
            -derivedDataPath "$UNSIGNED_DERIVED_DATA" \
            CODE_SIGNING_ALLOWED=NO \
            CODE_SIGNING_REQUIRED=NO \
            CODE_SIGN_IDENTITY= \
            DEVELOPMENT_TEAM= \
            PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID" \
            build
    fi

    verify_unsigned_app
    if [[ "$UNSIGNED_APP_ONLY" -eq 1 ]]; then
        echo "Unsigned iOS app integration build ready: $UNSIGNED_APP"
        exit 0
    fi

    if stage_is_current unsigned-ipa "$UNSIGNED_IPA_PATH" "$UNSIGNED_FINGERPRINT"; then
        echo "Skipping unsigned IPA packaging (current archive found)."
    else
        rm -rf "$UNSIGNED_PACKAGE_DIR"
        mkdir -p "$UNSIGNED_PACKAGE_DIR/Payload" "$UNSIGNED_EXPORT_DIR"
        ditto "$UNSIGNED_APP" "$UNSIGNED_PACKAGE_DIR/Payload/PackwrightX.app"
        local_temp_ipa="$UNSIGNED_IPA_PATH.tmp.$$"
        rm -f "$local_temp_ipa"
        (cd "$UNSIGNED_PACKAGE_DIR" && /usr/bin/zip -qry "$local_temp_ipa" Payload)
        /usr/bin/unzip -tq "$local_temp_ipa"
        mv "$local_temp_ipa" "$UNSIGNED_IPA_PATH"
        rm -rf "$UNSIGNED_PACKAGE_DIR"
        printf '%s\n' "$UNSIGNED_FINGERPRINT" > "$MARKER_DIR/unsigned-ipa.sha256"
    fi
    echo "Unsigned IPA ready for later sideload signing: $UNSIGNED_IPA_PATH"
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
