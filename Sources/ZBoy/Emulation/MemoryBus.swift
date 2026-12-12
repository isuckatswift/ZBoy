import Foundation

/// A deterministic, flat Game Boy address space. Cartridge banking and peripherals are not emulated.
struct MemoryBus {
    private let rom: Data
    private var videoRAM = [UInt8](repeating: 0, count: 0x2000)
    private var externalRAM = [UInt8](repeating: 0, count: 0x2000)
    private var workRAM = [UInt8](repeating: 0, count: 0x2000)
    private var oam = [UInt8](repeating: 0, count: 0xA0)
    private var ioRegisters = [UInt8](repeating: 0, count: 0x80)
    private var highRAM = [UInt8](repeating: 0, count: 0x7F)
    private var interruptEnable: UInt8 = 0

    init(rom: Data = Data()) {
        self.rom = rom
    }

    func readByte(at address: UInt16) -> UInt8 {
        switch address {
        case 0x0000...0x7FFF:
            guard Int(address) < rom.count else { return 0xFF }
            return rom[rom.index(rom.startIndex, offsetBy: Int(address))]
        case 0x8000...0x9FFF:
            return videoRAM[Int(address - 0x8000)]
        case 0xA000...0xBFFF:
            return externalRAM[Int(address - 0xA000)]
        case 0xC000...0xDFFF:
            return workRAM[Int(address - 0xC000)]
        case 0xE000...0xFDFF:
            return workRAM[Int(address - 0xE000)]
        case 0xFE00...0xFE9F:
            return oam[Int(address - 0xFE00)]
        case 0xFEA0...0xFEFF:
            return 0xFF
        case 0xFF00...0xFF7F:
            return ioRegisters[Int(address - 0xFF00)]
        case 0xFF80...0xFFFE:
            return highRAM[Int(address - 0xFF80)]
        case 0xFFFF:
            return interruptEnable
        default:
            return 0xFF
        }
    }

    mutating func writeByte(_ value: UInt8, at address: UInt16) {
        switch address {
        case 0x0000...0x7FFF, 0xFEA0...0xFEFF:
            return
        case 0x8000...0x9FFF:
            videoRAM[Int(address - 0x8000)] = value
        case 0xA000...0xBFFF:
            externalRAM[Int(address - 0xA000)] = value
        case 0xC000...0xDFFF:
            workRAM[Int(address - 0xC000)] = value
        case 0xE000...0xFDFF:
            workRAM[Int(address - 0xE000)] = value
        case 0xFE00...0xFE9F:
            oam[Int(address - 0xFE00)] = value
        case 0xFF00...0xFF7F:
            ioRegisters[Int(address - 0xFF00)] = value
        case 0xFF80...0xFFFE:
            highRAM[Int(address - 0xFF80)] = value
        case 0xFFFF:
            interruptEnable = value
        default:
            return
        }
    }

    func readWord(at address: UInt16) -> UInt16 {
        let low = UInt16(readByte(at: address))
        let high = UInt16(readByte(at: address &+ 1))
        return low | high << 8
    }

    mutating func writeWord(_ value: UInt16, at address: UInt16) {
        writeByte(UInt8(truncatingIfNeeded: value), at: address)
        writeByte(UInt8(truncatingIfNeeded: value >> 8), at: address &+ 1)
    }
}
