import XCTest
@testable import ZBoy

final class CartridgeLoaderTests: XCTestCase {
    func testUnsupportedFileExtension() throws {
        let url = try writeTemporaryFile(data: makeROM(), extension: "txt")
        defer { try? FileManager.default.removeItem(at: url) }

        XCTAssertThrowsError(try CartridgeLoader().load(from: url)) { error in
            XCTAssertEqual(error as? CartridgeError, .unsupportedFileExtension("txt"))
        }
    }

    func testTruncatedROMIsRejected() throws {
        let url = try writeTemporaryFile(data: Data(repeating: 0, count: 0x14F), extension: "gb")
        defer { try? FileManager.default.removeItem(at: url) }

        XCTAssertThrowsError(try CartridgeLoader().load(from: url)) { error in
            XCTAssertEqual(error as? CartridgeError, .fileTooSmall(actualSize: 0x14F))
        }
    }

    func testValidSyntheticROMLoads() throws {
        let rom = makeROM()
        let url = try writeTemporaryFile(data: rom, extension: "gb")
        defer { try? FileManager.default.removeItem(at: url) }

        let cartridge = try CartridgeLoader().load(from: url)
        XCTAssertEqual(cartridge.actualFileSizeBytes, 32 * 1024)
        XCTAssertEqual(cartridge.romData.count, rom.count)
        XCTAssertTrue(cartridge.matchesDeclaredROMSize)
        XCTAssertTrue(cartridge.isHeaderChecksumValid)
        XCTAssertEqual(cartridge.filename, url.lastPathComponent)
    }

    func testFileSizeMismatchIsPreservedAsMetadata() throws {
        let rom = makeROM(size: 0x8001)
        let url = try writeTemporaryFile(data: rom, extension: "gbc")
        defer { try? FileManager.default.removeItem(at: url) }

        let cartridge = try CartridgeLoader().load(from: url)
        XCTAssertFalse(cartridge.matchesDeclaredROMSize)
        XCTAssertEqual(cartridge.actualFileSizeBytes, 0x8001)
    }

    func testMalformedTruncatedHeaderIsReported() throws {
        let url = try writeTemporaryFile(data: Data(repeating: 0, count: 12), extension: "gbc")
        defer { try? FileManager.default.removeItem(at: url) }

        XCTAssertThrowsError(try CartridgeLoader().load(from: url)) { error in
            XCTAssertEqual(error as? CartridgeError, .fileTooSmall(actualSize: 12))
        }
    }

    func testInvalidChecksumLoadsWithWarningMetadata() throws {
        var rom = makeROM()
        rom[0x14D] ^= 0x01
        let url = try writeTemporaryFile(data: rom, extension: "gb")
        defer { try? FileManager.default.removeItem(at: url) }

        let cartridge = try CartridgeLoader().load(from: url)
        XCTAssertFalse(cartridge.isHeaderChecksumValid)
    }

    private func writeTemporaryFile(data: Data, extension fileExtension: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(fileExtension)
        try data.write(to: url)
        return url
    }

    private func makeROM(size: Int = 32 * 1024) -> Data {
        var rom = Data(repeating: 0, count: size)
        let title = Array("TEST GAME".utf8)
        for (index, byte) in title.enumerated() {
            rom[0x134 + index] = byte
        }
        rom[0x147] = 0x00
        rom[0x148] = 0x00
        rom[0x149] = 0x00
        rom[0x14A] = 0x01
        rom[0x14B] = 0x33
        rom[0x14C] = 0x00
        rom[0x14D] = (0x134...0x14C).reduce(UInt8(0)) { checksum, offset in
            checksum &- rom[offset] &- 1
        }
        return rom
    }
}
