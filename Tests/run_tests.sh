#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."

echo "Running AndroidConnect verification tests..."

test -f LICENSE
test -f THIRD_PARTY_NOTICES.md

./build.sh

APP="Build/Test/Android Connect.app"
test -x "$APP/Contents/MacOS/AndroidConnect"
test -x "$APP/Contents/Resources/Engine/adb"
test -x "$APP/Contents/Resources/Engine/scrcpy"
test -f "$APP/Contents/Resources/Engine/scrcpy-server"
test -f "$APP/Contents/Info.plist"

codesign --verify --deep --strict "$APP"

echo "All tests passed."
