import Foundation

enum CPUError: Error, LocalizedError, Equatable {
    case unsupportedOpcode(value: UInt8, programCounter: UInt16)

    var errorDescription: String? {
        switch self {
        case .unsupportedOpcode(let value, let programCounter):
            return String(
                format: "Unsupported LR35902 opcode 0x%02X at address 0x%04X.",
                value,
                programCounter
            )
        }
    }
}
