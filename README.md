# Android Connect

A native macOS application for mirroring and controlling
Android devices from your Mac.

**Connect. Control. Seamlessly.**

## Features

- Native SwiftUI interface
- USB and wireless screen mirroring
- Up to 60 FPS
- Hardware-accelerated video decoding
- Audio forwarding
- Native trackpad gestures
- Pinch-to-zoom and rotation
- Android navigation gestures
- Borderless mirroring window
- Hover-activated window controls
- Phone screen-off mode
- Adjustable video bitrate

## Requirements

- Apple Silicon Mac
- Compatible Android device
- USB debugging or wireless debugging
- Homebrew dependencies
- FFmpeg, SDL3 and libusb

## Project Structure

- Sources: Native SwiftUI application
- Resources: Application resources
- Engine: Local mirroring binaries
- scrcpy-source: Customized scrcpy source code

## Development Status

The development dashboard includes automatic reconnection, USB preference,
wireless pairing by code or QR, and USB-assisted hotspot mirroring. The
hotspot controls require confirmation before enabling legacy wireless ADB,
which is unencrypted. Disable Hotspot Mirroring checks the phone over USB
before reporting that legacy wireless ADB is off.

Native hotspot deactivation (Step 91H.4) was verified on a MacBook Pro M4
and a Samsung Galaxy S24 Ultra.

## Local build

`./build.sh` compiles and locally signs the application in
`Build/Test/Android Connect.app`. It requires a locally prepared app bundle
containing `Contents/Resources/Engine` with ADB, the custom scrcpy client
and its matching scrcpy server. The default source bundle is
`Build/Android Connect.app`. To use a different engine bundle, run:

```sh
ANDROID_CONNECT_ENGINE_APP="/path/to/Android Connect.app" ./build.sh
```

The script also copies the source bundle's `Contents/Frameworks` when
present. The engine binaries are local build inputs.
Builds using Xcode 26 or later compile the layered macOS icon from
`Resources/AppIcon.icon`. Builds using the Command Line Tools use the
bundled `AppIcon.icns` fallback.

## Credits

Android Connect uses a customized version of scrcpy,
originally developed by Genymobile.

https://github.com/Genymobile/scrcpy

The scrcpy source retains its Apache 2.0 license.

Android Connect is an independent project and is not
affiliated with Apple, Google, Samsung or Genymobile.

## Roadmap

- Improved wireless discovery
- Camera forwarding research
- Microphone forwarding research
- Universal macOS builds
- Standalone application distribution
