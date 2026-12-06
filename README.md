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

Version 1.0 - Initial development release.

Tested on MacBook Pro M4 and Samsung Galaxy S24 Ultra.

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
