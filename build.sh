#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"

ROOT="$PWD"
APP="$ROOT/Build/Test/Android Connect.app"
ENGINE_APP="${ANDROID_CONNECT_ENGINE_APP:-$ROOT/Build/Android Connect.app}"
ENGINE="$ENGINE_APP/Contents/Resources/Engine"

for engine_file in adb scrcpy scrcpy-server; do
    if [[ ! -f "$ENGINE/$engine_file" ]]; then
        echo "Missing engine file: $ENGINE/$engine_file" >&2
        exit 1
    fi
done

echo "Building Android Connect..."

mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources/Engine"

echo "Compiling native Swift application..."

xcrun swiftc -O -parse-as-library \
    Sources/AndroidConnect.swift \
    -o "$APP/Contents/MacOS/AndroidConnect" \
    -framework SwiftUI \
    -framework AppKit \
    -framework Combine

echo "Installing application resources..."

cp Resources/Info.plist "$APP/Contents/"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"

if xcrun --find actool >/dev/null 2>&1; then
    ICON_BUILD="$(mktemp -d "$ROOT/Build/Test/icon.XXXXXX")"
    trap 'rm -rf "$ICON_BUILD"' EXIT
    xcrun actool Resources/AppIcon.icon \
        --compile "$ICON_BUILD" \
        --output-partial-info-plist "$ICON_BUILD/IconInfo.plist" \
        --app-icon AppIcon --target-device mac --platform macosx \
        --minimum-deployment-target 26.0 --development-region en \
        --enable-on-demand-resources NO --notices --warnings
    if [[ ! -s "$ICON_BUILD/Assets.car" || ! -s "$ICON_BUILD/AppIcon.icns" ]]; then
        echo "The icon compiler did not produce the app icon files." >&2
        exit 1
    fi
    cp "$ICON_BUILD/Assets.car" "$ICON_BUILD/AppIcon.icns" "$APP/Contents/Resources/"
    /usr/libexec/PlistBuddy -c 'Add :CFBundleIconName string AppIcon' \
        "$APP/Contents/Info.plist"
else
    rm -f "$APP/Contents/Resources/Assets.car"
    echo "Using AppIcon.icns. Install Xcode 26 or later to build the layered Mac icon."
fi

echo "Bundling custom Android engine..."

cp -R "$ENGINE/." "$APP/Contents/Resources/Engine/"
if [[ -d "$ENGINE_APP/Contents/Frameworks" ]]; then
    mkdir -p "$APP/Contents/Frameworks"
    cp -R "$ENGINE_APP/Contents/Frameworks/." "$APP/Contents/Frameworks/"
fi

chmod +x "$APP/Contents/MacOS/AndroidConnect"
chmod +x "$APP/Contents/Resources/Engine/adb"
chmod +x "$APP/Contents/Resources/Engine/scrcpy"

echo "Signing application locally..."

codesign --force --deep --sign - "$APP"

echo "Build successful!"
echo "$APP"
