import Foundation

struct Cartridge: Sendable {
    let filename: String
    let header: CartridgeHeader
    let romData: Data
    let actualFileSizeBytes: Int

    var matchesDeclaredROMSize: Bool {
        actualFileSizeBytes == header.declaredROMSizeBytes
    }

    var isHeaderChecksumValid: Bool {
        header.isHeaderChecksumValid
    }
}
