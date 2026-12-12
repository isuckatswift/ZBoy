import Foundation

struct LR35902CPU {
    var registers: CPURegisters
    private(set) var interruptMasterEnable = false
    private(set) var isHalted = false
    private(set) var isStopped = false
    private var imeEnableDelay = 0
    private var haltBug = false

    init(registers: CPURegisters = CPURegisters()) {
        self.registers = registers
    }

    /// Executes one instruction, or one halted/stopped/interrupt transition, returning machine cycles.
    /// Timer, PPU, and peripheral interrupt timing are intentionally outside this CPU.
    mutating func step(bus: inout MemoryBus) throws -> Int {
        let pendingInterrupts = bus.readByte(at: 0xFF0F) & bus.readByte(at: 0xFFFF) & 0x1F

        if isHalted || isStopped {
            if pendingInterrupts == 0 { return 1 }
            isHalted = false
            isStopped = false
        }

        if interruptMasterEnable, pendingInterrupts != 0 {
            serviceInterrupt(pendingInterrupts, bus: &bus)
            return 5
        }

        let opcodeAddress = registers.pc
        let opcode = fetchByte(bus: bus)
        let cycles: Int

        switch opcode {
        case 0x40...0x7F:
            if opcode == 0x76 {
                let pending = bus.readByte(at: 0xFF0F) & bus.readByte(at: 0xFFFF) & 0x1F
                if !interruptMasterEnable && pending != 0 {
                    haltBug = true
                } else {
                    isHalted = true
                }
                cycles = 1
            } else {
                let destination = (opcode >> 3) & 0x07
                let source = opcode & 0x07
                let value = readRegister(source, bus: bus)
                writeRegister(destination, value: value, bus: &bus)
                cycles = destination == 6 || source == 6 ? 2 : 1
            }

        case 0x80...0xBF:
            let operation = (opcode >> 3) & 0x07
            let value = readRegister(opcode & 0x07, bus: bus)
            performAccumulatorOperation(operation, value: value)
            cycles = opcode & 0x07 == 6 ? 2 : 1

        case 0x00...0x3F:
            cycles = try executeLowOpcode(opcode, bus: &bus, opcodeAddress: opcodeAddress)

        default:
            cycles = try executeHighOpcode(opcode, bus: &bus, opcodeAddress: opcodeAddress)
        }

        advanceDelayedIME()
        return cycles
    }

    private mutating func executeLowOpcode(
        _ opcode: UInt8,
        bus: inout MemoryBus,
        opcodeAddress: UInt16
    ) throws -> Int {
        if opcode & 0xCF == 0x01 {
            let pair = (opcode >> 4) & 0x03
            let value = fetchWord(bus: bus)
            writePair(pair, value: value, stackPair: false)
            return 3
        }
        if opcode & 0xCF == 0x03 {
            let pair = (opcode >> 4) & 0x03
            writePair(pair, value: readPair(pair, stackPair: false) &+ 1, stackPair: false)
            return 2
        }
        if opcode & 0xCF == 0x0B {
            let pair = (opcode >> 4) & 0x03
            writePair(pair, value: readPair(pair, stackPair: false) &- 1, stackPair: false)
            return 2
        }
        if opcode & 0xC7 == 0x04 {
            let register = (opcode >> 3) & 0x07
            let value = readRegister(register, bus: bus)
            let result = value &+ 1
            registers.setFlags(
                zero: result == 0,
                subtract: false,
                halfCarry: (value & 0x0F) == 0x0F
            )
            writeRegister(register, value: result, bus: &bus)
            return register == 6 ? 3 : 1
        }
        if opcode & 0xC7 == 0x05 {
            let register = (opcode >> 3) & 0x07
            let value = readRegister(register, bus: bus)
            let result = value &- 1
            registers.setFlags(
                zero: result == 0,
                subtract: true,
                halfCarry: value & 0x0F == 0
            )
            writeRegister(register, value: result, bus: &bus)
            return register == 6 ? 3 : 1
        }
        if opcode & 0xC7 == 0x06 {
            let register = (opcode >> 3) & 0x07
            let value = fetchByte(bus: bus)
            writeRegister(register, value: value, bus: &bus)
            return register == 6 ? 3 : 2
        }
        if opcode & 0xCF == 0x09 {
            let pair = (opcode >> 4) & 0x03
            let left = registers.hl
            let right = readPair(pair, stackPair: false)
            let result = UInt32(left) + UInt32(right)
            registers.setFlags(
                subtract: false,
                halfCarry: UInt32(left & 0x0FFF) + UInt32(right & 0x0FFF) > 0x0FFF,
                carry: result > 0xFFFF
            )
            registers.hl = UInt16(truncatingIfNeeded: result)
            return 2
        }

        switch opcode {
        case 0x00:
            return 1
        case 0x02, 0x12, 0x22, 0x32:
            let address = registersForIndirectStore(opcode)
            bus.writeByte(registers.a, at: address)
            updateHLAfterIndirect(opcode)
            return 2
        case 0x07:
            let carry = registers.a & 0x80 != 0
            registers.a = (registers.a << 1) | (carry ? 1 : 0)
            registers.setFlags(zero: false, subtract: false, halfCarry: false, carry: carry)
            return 1
        case 0x0F:
            let carry = registers.a & 0x01 != 0
            registers.a = (registers.a >> 1) | (carry ? 0x80 : 0)
            registers.setFlags(zero: false, subtract: false, halfCarry: false, carry: carry)
            return 1
        case 0x08:
            let address = fetchWord(bus: bus)
            bus.writeWord(registers.sp, at: address)
            return 5
        case 0x0A, 0x1A, 0x2A, 0x3A:
            registers.a = bus.readByte(at: registersForIndirectLoad(opcode))
            updateHLAfterIndirect(opcode)
            return 2
        case 0x10:
            _ = fetchByte(bus: bus)
            isStopped = true
            return 1
        case 0x17:
            let oldCarry = registers.flag(.carry)
            let carry = registers.a & 0x80 != 0
            registers.a = (registers.a << 1) | (oldCarry ? 1 : 0)
            registers.setFlags(zero: false, subtract: false, halfCarry: false, carry: carry)
            return 1
        case 0x18:
            let offset = fetchByte(bus: bus)
            jumpRelative(by: offset)
            return 3
        case 0x1F:
            let oldCarry = registers.flag(.carry)
            let carry = registers.a & 0x01 != 0
            registers.a = (registers.a >> 1) | (oldCarry ? 0x80 : 0)
            registers.setFlags(zero: false, subtract: false, halfCarry: false, carry: carry)
            return 1
        case 0x20, 0x28, 0x30, 0x38:
            let offset = fetchByte(bus: bus)
            if condition((opcode >> 3) & 0x03) {
                jumpRelative(by: offset)
                return 3
            }
            return 2
        case 0x27:
            decimalAdjustAccumulator()
            return 1
        case 0x2F:
            registers.a = ~registers.a
            registers.setFlags(subtract: true, halfCarry: true)
            return 1
        case 0x37:
            registers.setFlags(subtract: false, halfCarry: false, carry: true)
            return 1
        case 0x3F:
            registers.setFlags(subtract: false, halfCarry: false, carry: !registers.flag(.carry))
            return 1
        default:
            throw CPUError.unsupportedOpcode(value: opcode, programCounter: opcodeAddress)
        }
    }

    private mutating func executeHighOpcode(
        _ opcode: UInt8,
        bus: inout MemoryBus,
        opcodeAddress: UInt16
    ) throws -> Int {
        if opcode & 0xE7 == 0xC0 {
            let take = condition((opcode >> 3) & 0x03)
            if take {
                registers.pc = popWord(bus: &bus)
                return 5
            }
            return 2
        }
        if opcode & 0xCF == 0xC1 {
            let pair = (opcode >> 4) & 0x03
            writePair(pair, value: popWord(bus: &bus), stackPair: true)
            return 3
        }
        if opcode & 0xE7 == 0xC2 {
            let address = fetchWord(bus: bus)
            if condition((opcode >> 3) & 0x03) {
                registers.pc = address
                return 4
            }
            return 3
        }
        if opcode & 0xE7 == 0xC4 {
            let address = fetchWord(bus: bus)
            if condition((opcode >> 3) & 0x03) {
                pushWord(registers.pc, bus: &bus)
                registers.pc = address
                return 6
            }
            return 3
        }
        if opcode & 0xCF == 0xC5 {
            let pair = (opcode >> 4) & 0x03
            pushWord(readPair(pair, stackPair: true), bus: &bus)
            return 4
        }
        if opcode & 0xC7 == 0xC6 {
            let value = fetchByte(bus: bus)
            performAccumulatorOperation((opcode >> 3) & 0x07, value: value)
            return 2
        }
        if opcode & 0xC7 == 0xC7 {
            pushWord(registers.pc, bus: &bus)
            registers.pc = UInt16(opcode & 0x38)
            return 4
        }

        switch opcode {
        case 0xC3:
            registers.pc = fetchWord(bus: bus)
            return 4
        case 0xC9:
            registers.pc = popWord(bus: &bus)
            return 4
        case 0xCB:
            let cbOpcode = fetchByte(bus: bus)
            return executeCB(cbOpcode, bus: &bus)
        case 0xCD:
            let address = fetchWord(bus: bus)
            pushWord(registers.pc, bus: &bus)
            registers.pc = address
            return 6
        case 0xD9:
            registers.pc = popWord(bus: &bus)
            interruptMasterEnable = true
            imeEnableDelay = 0
            return 4
        case 0xE0:
            let address = 0xFF00 | UInt16(fetchByte(bus: bus))
            bus.writeByte(registers.a, at: address)
            return 3
        case 0xE2:
            bus.writeByte(registers.a, at: 0xFF00 | UInt16(registers.c))
            return 2
        case 0xE8:
            let offset = fetchByte(bus: bus)
            registers.sp = addSignedByteToStackPointer(offset)
            return 4
        case 0xE9:
            registers.pc = registers.hl
            return 1
        case 0xEA:
            let address = fetchWord(bus: bus)
            bus.writeByte(registers.a, at: address)
            return 4
        case 0xF0:
            let address = 0xFF00 | UInt16(fetchByte(bus: bus))
            registers.a = bus.readByte(at: address)
            return 3
        case 0xF2:
            registers.a = bus.readByte(at: 0xFF00 | UInt16(registers.c))
            return 2
        case 0xF3:
            interruptMasterEnable = false
            imeEnableDelay = 0
            return 1
        case 0xF8:
            let offset = fetchByte(bus: bus)
            registers.hl = addSignedByteToStackPointer(offset)
            return 3
        case 0xF9:
            registers.sp = registers.hl
            return 2
        case 0xFA:
            let address = fetchWord(bus: bus)
            registers.a = bus.readByte(at: address)
            return 4
        case 0xFB:
            imeEnableDelay = 2
            return 1
        default:
            throw CPUError.unsupportedOpcode(value: opcode, programCounter: opcodeAddress)
        }
    }

    private mutating func executeCB(_ opcode: UInt8, bus: inout MemoryBus) -> Int {
        let operation = opcode >> 6
        let bitOrOperation = (opcode >> 3) & 0x07
        let register = opcode & 0x07
        let value = readRegister(register, bus: bus)

        switch operation {
        case 0:
            let result: UInt8
            let carry: Bool
            switch bitOrOperation {
            case 0:
                carry = value & 0x80 != 0
                result = (value << 1) | (carry ? 1 : 0)
            case 1:
                carry = value & 0x01 != 0
                result = (value >> 1) | (carry ? 0x80 : 0)
            case 2:
                let oldCarry = registers.flag(.carry)
                carry = value & 0x80 != 0
                result = (value << 1) | (oldCarry ? 1 : 0)
            case 3:
                let oldCarry = registers.flag(.carry)
                carry = value & 0x01 != 0
                result = (value >> 1) | (oldCarry ? 0x80 : 0)
            case 4:
                carry = value & 0x80 != 0
                result = value << 1
            case 5:
                carry = value & 0x01 != 0
                result = (value >> 1) | (value & 0x80)
            case 6:
                carry = false
                result = (value << 4) | (value >> 4)
            default:
                carry = value & 0x01 != 0
                result = value >> 1
            }
            writeRegister(register, value: result, bus: &bus)
            registers.setFlags(zero: result == 0, subtract: false, halfCarry: false, carry: carry)
        case 1:
            let isSet = value & (1 << bitOrOperation) != 0
            registers.setFlags(zero: !isSet, subtract: false, halfCarry: true)
        case 2:
            writeRegister(register, value: value & ~(1 << bitOrOperation), bus: &bus)
        default:
            writeRegister(register, value: value | (1 << bitOrOperation), bus: &bus)
        }

        if register == 6 {
            return operation == 1 ? 3 : 4
        }
        return 2
    }

    private mutating func performAccumulatorOperation(_ operation: UInt8, value: UInt8) {
        let original = registers.a
        let carryIn: UInt16 = registers.flag(.carry) ? 1 : 0

        switch operation {
        case 0, 1:
            let carry: UInt16 = operation == 1 ? carryIn : 0
            let result = UInt16(original) + UInt16(value) + carry
            let byte = UInt8(truncatingIfNeeded: result)
            registers.a = byte
            registers.setFlags(
                zero: byte == 0,
                subtract: false,
                halfCarry: UInt16(original & 0x0F) + UInt16(value & 0x0F) + carry > 0x0F,
                carry: result > 0xFF
            )
        case 2, 3, 7:
            let borrow: UInt16 = operation == 3 ? carryIn : 0
            let subtrahend = UInt16(value) + borrow
            let result = UInt8(truncatingIfNeeded: UInt16(original) &- subtrahend)
            if operation != 7 { registers.a = result }
            registers.setFlags(
                zero: result == 0,
                subtract: true,
                halfCarry: UInt16(original & 0x0F) < UInt16(value & 0x0F) + borrow,
                carry: UInt16(original) < subtrahend
            )
        case 4:
            registers.a &= value
            registers.setFlags(zero: registers.a == 0, subtract: false, halfCarry: true, carry: false)
        case 5:
            registers.a ^= value
            registers.setFlags(zero: registers.a == 0, subtract: false, halfCarry: false, carry: false)
        default:
            registers.a |= value
            registers.setFlags(zero: registers.a == 0, subtract: false, halfCarry: false, carry: false)
        }
    }

    private mutating func decimalAdjustAccumulator() {
        var correction: UInt8 = 0
        var carry = registers.flag(.carry)

        if !registers.flag(.subtract) {
            if registers.flag(.halfCarry) || registers.a & 0x0F > 9 { correction |= 0x06 }
            if carry || registers.a > 0x99 {
                correction |= 0x60
                carry = true
            }
            registers.a = registers.a &+ correction
        } else {
            if registers.flag(.halfCarry) { correction |= 0x06 }
            if carry { correction |= 0x60 }
            registers.a = registers.a &- correction
        }

        registers.setFlags(
            zero: registers.a == 0,
            halfCarry: false,
            carry: carry
        )
    }

    private mutating func addSignedByteToStackPointer(_ rawOffset: UInt8) -> UInt16 {
        let oldSP = registers.sp
        let signedOffset = Int16(Int8(bitPattern: rawOffset))
        let result = UInt16(truncatingIfNeeded: Int32(oldSP) + Int32(signedOffset))
        let xor = oldSP ^ UInt16(bitPattern: signedOffset) ^ result
        registers.setFlags(
            zero: false,
            subtract: false,
            halfCarry: xor & 0x0010 != 0,
            carry: xor & 0x0100 != 0
        )
        return result
    }

    private func condition(_ index: UInt8) -> Bool {
        switch index {
        case 0: return !registers.flag(.zero)
        case 1: return registers.flag(.zero)
        case 2: return !registers.flag(.carry)
        default: return registers.flag(.carry)
        }
    }

    private mutating func jumpRelative(by offset: UInt8) {
        registers.pc = UInt16(truncatingIfNeeded: Int32(registers.pc) + Int32(Int8(bitPattern: offset)))
    }

    private mutating func fetchByte(bus: MemoryBus) -> UInt8 {
        let value = bus.readByte(at: registers.pc)
        if haltBug {
            haltBug = false
        } else {
            registers.pc &+= 1
        }
        return value
    }

    private mutating func fetchWord(bus: MemoryBus) -> UInt16 {
        let low = UInt16(fetchByte(bus: bus))
        let high = UInt16(fetchByte(bus: bus))
        return low | high << 8
    }

    private func readRegister(_ index: UInt8, bus: MemoryBus) -> UInt8 {
        switch index {
        case 0: return registers.b
        case 1: return registers.c
        case 2: return registers.d
        case 3: return registers.e
        case 4: return registers.h
        case 5: return registers.l
        case 6: return bus.readByte(at: registers.hl)
        default: return registers.a
        }
    }

    private mutating func writeRegister(_ index: UInt8, value: UInt8, bus: inout MemoryBus) {
        switch index {
        case 0: registers.b = value
        case 1: registers.c = value
        case 2: registers.d = value
        case 3: registers.e = value
        case 4: registers.h = value
        case 5: registers.l = value
        case 6: bus.writeByte(value, at: registers.hl)
        default: registers.a = value
        }
    }

    private func readPair(_ index: UInt8, stackPair: Bool) -> UInt16 {
        switch index {
        case 0: return registers.bc
        case 1: return registers.de
        case 2: return registers.hl
        default: return stackPair ? registers.af : registers.sp
        }
    }

    private mutating func writePair(_ index: UInt8, value: UInt16, stackPair: Bool) {
        switch index {
        case 0: registers.bc = value
        case 1: registers.de = value
        case 2: registers.hl = value
        default:
            if stackPair {
                registers.af = value
            } else {
                registers.sp = value
            }
        }
    }

    private func registersForIndirectStore(_ opcode: UInt8) -> UInt16 {
        switch opcode {
        case 0x02: return registers.bc
        case 0x12: return registers.de
        default: return registers.hl
        }
    }

    private func registersForIndirectLoad(_ opcode: UInt8) -> UInt16 {
        switch opcode {
        case 0x0A: return registers.bc
        case 0x1A: return registers.de
        default: return registers.hl
        }
    }

    private mutating func updateHLAfterIndirect(_ opcode: UInt8) {
        if opcode == 0x22 || opcode == 0x2A {
            registers.hl &+= 1
        } else if opcode == 0x32 || opcode == 0x3A {
            registers.hl &-= 1
        }
    }

    private mutating func pushWord(_ value: UInt16, bus: inout MemoryBus) {
        registers.sp &-= 1
        bus.writeByte(UInt8(truncatingIfNeeded: value >> 8), at: registers.sp)
        registers.sp &-= 1
        bus.writeByte(UInt8(truncatingIfNeeded: value), at: registers.sp)
    }

    private mutating func popWord(bus: inout MemoryBus) -> UInt16 {
        let low = UInt16(bus.readByte(at: registers.sp))
        registers.sp &+= 1
        let high = UInt16(bus.readByte(at: registers.sp))
        registers.sp &+= 1
        return low | high << 8
    }

    private mutating func serviceInterrupt(_ pending: UInt8, bus: inout MemoryBus) {
        let bit = UInt8(pending.trailingZeroBitCount)
        let interruptFlags = bus.readByte(at: 0xFF0F)
        bus.writeByte(interruptFlags & ~(1 << bit), at: 0xFF0F)
        interruptMasterEnable = false
        imeEnableDelay = 0
        isHalted = false
        isStopped = false
        pushWord(registers.pc, bus: &bus)
        registers.pc = 0x0040 &+ UInt16(bit) * 8
    }

    private mutating func advanceDelayedIME() {
        guard imeEnableDelay > 0 else { return }
        imeEnableDelay -= 1
        if imeEnableDelay == 0 {
            interruptMasterEnable = true
        }
    }
}
