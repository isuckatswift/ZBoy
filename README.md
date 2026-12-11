# ZBoy

ZBoy is an independent Game Boy emulator project for iPhone and iPad. Cartridge import, cartridge header parsing, and cartridge metadata validation are implemented. Mapper execution and CPU execution are not implemented, so games cannot run yet.

## Project status

**Current stage:** Cartridge loading and validation

- **Platforms:** iOS and iPadOS
- **Language:** Swift
- **UI framework:** SwiftUI
- **Build system:** XcodeGen and GitHub Actions
- **Cartridge import:** Implemented for user-provided `.gb` and `.gbc` files
- **Header parsing and metadata validation:** Implemented
- **Mapper and CPU execution:** Not implemented; games cannot run yet

ROM files are not included. Import a legally obtained ROM from the Files app to inspect its cartridge metadata; loading a ROM does not run it.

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

## Build and tests

Generate the Xcode project with XcodeGen, then build or test the `ZBoy` scheme for an iOS Simulator using Xcode. GitHub Actions generates the project, builds the unsigned simulator app, and runs the unit tests on pushes and pull requests targeting `main`; the workflow can also be started manually.
