# ZBoy

ZBoy is an independent Game Boy emulator project for iPhone and iPad. It can import and inspect user-provided ROMs and now includes a foundational memory bus and LR35902 CPU core. Graphics, audio, complete hardware timing, and a playable interface are not implemented; ZBoy cannot play games yet.

## Project status

**Current stage:** Memory bus and LR35902 CPU foundation

- **Platforms:** iOS and iPadOS
- **Language:** Swift
- **UI framework:** SwiftUI
- **Build system:** XcodeGen and GitHub Actions
- **Cartridge import:** Implemented for user-provided `.gb` and `.gbc` files
- **Header parsing and metadata validation:** Implemented
- **Memory bus:** Implemented with ROM-only direct reads, VRAM, cartridge RAM storage, work/echo RAM, OAM, I/O, high RAM, and interrupt registers
- **LR35902 CPU:** Implements all documented legal base and CB-prefixed instructions, register/flag operations, machine-cycle counts, and basic interrupt-enable/halt state
- **Cartridge banking/mappers:** Not implemented; only direct ROM access is available
- **Graphics, audio, and full gameplay:** Not implemented; games cannot run yet

ROM files are not included. Import a legally obtained ROM from the Files app to inspect its cartridge metadata. The CPU core is not connected to a complete emulation loop, and loading a ROM does not run it.

## Emulation limitations

The memory bus does not implement cartridge banking or mapper behavior. The CPU's interrupt registers and basic IME/HALT/STOP transitions are present, but hardware interrupt timing is not integrated with timers, graphics, or other peripherals. The PPU, APU, input/timing integration, and playable interface remain future work.

## Roadmap

1. Application foundation
2. Cartridge loading and validation
3. Memory bus and LR35902 CPU foundation
4. Game Boy PPU
5. Input handling and timing
6. Audio
7. Integration and testing
8. IPA distribution

## Build and tests

Generate the Xcode project with XcodeGen, then build or test the `ZBoy` scheme for an iOS Simulator using Xcode. Run the tests with `xcodebuild -project ZBoy.xcodeproj -scheme ZBoy -destination 'platform=iOS Simulator,name=iPhone 16' CODE_SIGNING_ALLOWED=NO test`. GitHub Actions generates the project, builds the unsigned simulator app, and runs the unit tests on pushes and pull requests targeting `main`; the workflow can also be started manually.
