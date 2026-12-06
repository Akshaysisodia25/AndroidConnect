#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"

ROOT="$PWD"
APP="$ROOT/Build/Test/Android Connect.app"
ENGINE="$ROOT/Build/Android Connect.app/Contents/Resources/Engine"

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

chmod +x "$APP/Contents/MacOS/AndroidConnect"
chmod +x "$APP/Contents/Resources/Engine/adb"
chmod +x "$APP/Contents/Resources/Engine/scrcpy"

echo "Signing application locally..."

codesign --force --deep --sign - "$APP"

echo "Build successful!"
echo "$APP"
