# ZBoy

ZBoy is an independent Game Boy emulator project for iPhone and iPad. This repository currently establishes the native iOS application foundation; emulation is not implemented yet, and the app does not run games.

## Project status

**Current stage:** Foundation

- **Platforms:** iOS and iPadOS
- **Language:** Swift
- **UI framework:** SwiftUI
- **Build system:** XcodeGen and GitHub Actions

## Roadmap

1. Application foundation
2. Cartridge loading and validation
3. Memory bus
4. LR35902 CPU
5. Game Boy PPU
6. Input handling and timing
7. Audio
8. Integration and testing
9. IPA distribution

## Build

Generate the Xcode project with XcodeGen, then build the `ZBoy` scheme for an iOS Simulator using Xcode. The GitHub Actions workflow performs this unsigned simulator build on pushes and pull requests targeting `main`, and can also be started manually.
