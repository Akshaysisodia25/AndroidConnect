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
