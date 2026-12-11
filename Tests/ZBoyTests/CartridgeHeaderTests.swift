import XCTest
@testable import ZBoy

final class CartridgeHeaderTests: XCTestCase {
    func testStandardROMSizeCodes() throws {
        XCTAssertEqual(try makeHeader(romSize: 0x00).declaredROMSizeBytes, 32 * 1024)
        XCTAssertEqual(try makeHeader(romSize: 0x01).declaredROMSizeBytes, 64 * 1024)
        XCTAssertEqual(try makeHeader(romSize: 0x52).declaredROMSizeBytes, 72 * 16 * 1024)
    }

    func testRAMSizeCodes() throws {
        XCTAssertEqual(try makeHeader(ramSize: 0x01).declaredRAMSizeBytes, 2 * 1024)
        XCTAssertEqual(try makeHeader(ramSize: 0x02).declaredRAMSizeBytes, 8 * 1024)
        XCTAssertEqual(try makeHeader(ramSize: 0x03).declaredRAMSizeBytes, 32 * 1024)
    }

    func testKnownCartridgeTypes() throws {
        XCTAssertEqual(try makeHeader(cartridgeType: 0x00).cartridgeTypeDescription, "ROM ONLY")
        XCTAssertEqual(try makeHeader(cartridgeType: 0x01).cartridgeTypeDescription, "MBC1")
        XCTAssertEqual(try makeHeader(cartridgeType: 0x11).cartridgeTypeDescription, "MBC3")
        XCTAssertEqual(try makeHeader(cartridgeType: 0x19).cartridgeTypeDescription, "MBC5")
    }

    func testCGBAndSGBFlags() throws {
        let header = try makeHeader(cgbFlag: 0x80, sgbFlag: 0x03)
        XCTAssertTrue(header.supportsGameBoyColor)
        XCTAssertTrue(header.supportsSuperGameBoy)
    }

    func testCGBTitleDoesNotIncludeFlagOrManufacturerBytes() throws {
        let header = try makeHeader(title: "COLOR GAME", cgbFlag: 0x80)
        XCTAssertEqual(header.title, "COLOR GAME")
    }

    func testEmptyTitleUsesFallback() throws {
        XCTAssertEqual(try makeHeader(title: "").title, "Unknown Game")
    }

    func testTitleTrimsNullCharactersAndWhitespace() throws {
        XCTAssertEqual(try makeHeader(title: "  TEST  ").title, "TEST")
    }

    func testHeaderShorterThanMinimumIsRejected() {
        XCTAssertThrowsError(try CartridgeHeader(data: Data(repeating: 0, count: 0x14F))) { error in
            XCTAssertEqual(error as? CartridgeError, .fileTooSmall(actualSize: 0x14F))
        }
    }

    func testUnknownROMSizeCodeIsTypedError() {
        XCTAssertThrowsError(try makeHeaderData(romSize: 0x09).mapHeader()) { error in
            XCTAssertEqual(error as? CartridgeError, .invalidROMSizeCode(0x09))
        }
    }

    func testUnknownRAMSizeCodeIsTypedError() {
        XCTAssertThrowsError(try makeHeaderData(ramSize: 0x06).mapHeader()) { error in
            XCTAssertEqual(error as? CartridgeError, .invalidRAMSizeCode(0x06))
        }
    }

    func testUnknownCartridgeTypeIsMarkedUnsupported() throws {
        XCTAssertEqual(
            try makeHeader(cartridgeType: 0x77).cartridgeTypeDescription,
            "Unsupported cartridge type (0x77)"
        )
    }

    func testHeaderChecksumCalculationAndValidation() throws {
        let data = makeHeaderData()
        let header = try CartridgeHeader(data: data)
        XCTAssertEqual(header.storedHeaderChecksum, header.calculatedHeaderChecksum)
        XCTAssertTrue(header.isHeaderChecksumValid)

        var damagedData = data
        damagedData[0x14D] ^= 0xFF
        let damagedHeader = try CartridgeHeader(data: damagedData)
        XCTAssertFalse(damagedHeader.isHeaderChecksumValid)
    }

    private func makeHeader(
        title: String = "TEST GAME",
        cgbFlag: UInt8 = 0x00,
        sgbFlag: UInt8 = 0x00,
        cartridgeType: UInt8 = 0x00,
        romSize: UInt8 = 0x00,
        ramSize: UInt8 = 0x00
    ) throws -> CartridgeHeader {
        try CartridgeHeader(data: makeHeaderData(
            title: title,
            cgbFlag: cgbFlag,
            sgbFlag: sgbFlag,
            cartridgeType: cartridgeType,
            romSize: romSize,
            ramSize: ramSize
        ))
    }

    private func makeHeaderData(
        title: String = "TEST GAME",
        cgbFlag: UInt8 = 0x00,
        sgbFlag: UInt8 = 0x00,
        cartridgeType: UInt8 = 0x00,
        romSize: UInt8 = 0x00,
        ramSize: UInt8 = 0x00
    ) -> Data {
        var data = Data(repeating: 0, count: 0x150)
        let titleBytes = Array(title.utf8.prefix(cgbFlag == 0x80 || cgbFlag == 0xC0 ? 11 : 16))
        for (index, byte) in titleBytes.enumerated() {
            data[0x134 + index] = byte
        }
        data[0x143] = cgbFlag
        data[0x146] = sgbFlag
        data[0x147] = cartridgeType
        data[0x148] = romSize
        data[0x149] = ramSize
        data[0x14A] = 0x01
        data[0x14B] = 0x33
        data[0x14C] = 0x02
        data[0x14D] = calculateChecksum(data)
        return data
    }

    private func calculateChecksum(_ data: Data) -> UInt8 {
        (0x134...0x14C).reduce(UInt8(0)) { checksum, offset in
            checksum &- data[offset] &- 1
        }
    }
}

private extension Data {
    func mapHeader() throws -> CartridgeHeader {
        try CartridgeHeader(data: self)
    }
}
