import Foundation

struct CartridgeHeader: Sendable {
    let title: String
    let cgbFlag: UInt8
    let sgbFlag: UInt8
    let cartridgeTypeCode: UInt8
    let romSizeCode: UInt8
    let ramSizeCode: UInt8
    let destinationCode: UInt8
    let oldLicenseeCode: UInt8
    let romVersion: UInt8
    let storedHeaderChecksum: UInt8
    let calculatedHeaderChecksum: UInt8
    let globalChecksum: UInt16

    var supportsGameBoyColor: Bool {
        cgbFlag == 0x80 || cgbFlag == 0xC0
    }

    var supportsSuperGameBoy: Bool {
        sgbFlag == 0x03
    }

    var declaredROMSizeBytes: Int {
        Self.romSizes[romSizeCode] ?? 0
    }

    var declaredRAMSizeBytes: Int {
        Self.ramSizes[ramSizeCode] ?? 0
    }

    var cartridgeTypeDescription: String {
        Self.cartridgeTypes[cartridgeTypeCode]
            ?? String(format: "Unsupported cartridge type (0x%02X)", cartridgeTypeCode)
    }

    var destinationRegion: String {
        switch destinationCode {
        case 0x00: return "Japan"
        case 0x01: return "Non-Japan"
        default: return String(format: "Unknown (0x%02X)", destinationCode)
        }
    }

    var isHeaderChecksumValid: Bool {
        storedHeaderChecksum == calculatedHeaderChecksum
    }

    init(data: Data) throws {
        guard data.count >= 0x150 else {
            throw CartridgeError.fileTooSmall(actualSize: data.count)
        }

        func byte(at offset: Int) -> UInt8 {
            data[data.index(data.startIndex, offsetBy: offset)]
        }

        let cgbFlag = byte(at: 0x143)
        let titleEnd = (cgbFlag == 0x80 || cgbFlag == 0xC0) ? 0x13F : 0x144
        let titleBytes = (0x134..<titleEnd).map { byte(at: $0) }
        let decodedTitle = String(decoding: titleBytes, as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\0")))

        let romSizeCode = byte(at: 0x148)
        guard Self.romSizes[romSizeCode] != nil else {
            throw CartridgeError.invalidROMSizeCode(romSizeCode)
        }

        let ramSizeCode = byte(at: 0x149)
        guard Self.ramSizes[ramSizeCode] != nil else {
            throw CartridgeError.invalidRAMSizeCode(ramSizeCode)
        }

        var calculatedChecksum: UInt8 = 0
        for offset in 0x134...0x14C {
            calculatedChecksum = calculatedChecksum &- byte(at: offset) &- 1
        }

        self.title = decodedTitle.isEmpty ? "Unknown Game" : decodedTitle
        self.cgbFlag = cgbFlag
        self.sgbFlag = byte(at: 0x146)
        self.cartridgeTypeCode = byte(at: 0x147)
        self.romSizeCode = romSizeCode
        self.ramSizeCode = ramSizeCode
        self.destinationCode = byte(at: 0x14A)
        self.oldLicenseeCode = byte(at: 0x14B)
        self.romVersion = byte(at: 0x14C)
        self.storedHeaderChecksum = byte(at: 0x14D)
        self.calculatedHeaderChecksum = calculatedChecksum
        self.globalChecksum = UInt16(byte(at: 0x14E)) << 8 | UInt16(byte(at: 0x14F))
    }

    private static let romSizes: [UInt8: Int] = [
        0x00: 32 * 1024,
        0x01: 64 * 1024,
        0x02: 128 * 1024,
        0x03: 256 * 1024,
        0x04: 512 * 1024,
        0x05: 1024 * 1024,
        0x06: 2 * 1024 * 1024,
        0x07: 4 * 1024 * 1024,
        0x08: 8 * 1024 * 1024,
        0x52: 72 * 16 * 1024,
        0x53: 80 * 16 * 1024,
        0x54: 96 * 16 * 1024
    ]

    private static let ramSizes: [UInt8: Int] = [
        0x00: 0,
        0x01: 2 * 1024,
        0x02: 8 * 1024,
        0x03: 32 * 1024,
        0x04: 128 * 1024,
        0x05: 64 * 1024
    ]

    private static let cartridgeTypes: [UInt8: String] = [
        0x00: "ROM ONLY",
        0x01: "MBC1",
        0x02: "MBC1 + RAM",
        0x03: "MBC1 + RAM + BATTERY",
        0x05: "MBC2",
        0x06: "MBC2 + BATTERY",
        0x08: "ROM + RAM",
        0x09: "ROM + RAM + BATTERY",
        0x0F: "MBC3 + TIMER + BATTERY",
        0x10: "MBC3 + TIMER + RAM + BATTERY",
        0x11: "MBC3",
        0x12: "MBC3 + RAM",
        0x13: "MBC3 + RAM + BATTERY",
        0x19: "MBC5",
        0x1A: "MBC5 + RAM",
        0x1B: "MBC5 + RAM + BATTERY",
        0x1C: "MBC5 + RUMBLE",
        0x1D: "MBC5 + RUMBLE + RAM",
        0x1E: "MBC5 + RUMBLE + RAM + BATTERY",
        0x20: "MBC6",
        0x22: "MBC7 + SENSOR + RUMBLE + RAM + BATTERY",
        0xFC: "POCKET CAMERA",
        0xFD: "BANDAI TAMA5",
        0xFE: "HuC3",
        0xFF: "HuC1 + RAM + BATTERY"
    ]
}
