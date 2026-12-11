import Foundation

enum CartridgeError: Error, LocalizedError, Equatable {
    case unsupportedFileExtension(String)
    case unreadableFile
    case fileTooSmall(actualSize: Int)
    case invalidROMSizeCode(UInt8)
    case invalidRAMSizeCode(UInt8)
    case malformedHeader(String)

    var errorDescription: String? {
        switch self {
        case .unsupportedFileExtension(let fileExtension):
            return "Unsupported file type (\(fileExtension.isEmpty ? "no extension" : ".\(fileExtension)")). Choose a .gb or .gbc ROM."
        case .unreadableFile:
            return "The selected ROM could not be read. Check the file and try again."
        case .fileTooSmall(let actualSize):
            return "This file is too small to contain a complete Game Boy cartridge header (\(actualSize) bytes)."
        case .invalidROMSizeCode(let code):
            return String(format: "The cartridge header contains an unsupported ROM size code (0x%02X).", code)
        case .invalidRAMSizeCode(let code):
            return String(format: "The cartridge header contains an unsupported RAM size code (0x%02X).", code)
        case .malformedHeader(let reason):
            return "The cartridge header is malformed: \(reason)"
        }
    }
}
