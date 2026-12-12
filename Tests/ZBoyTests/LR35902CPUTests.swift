import XCTest
@testable import ZBoy

final class LR35902CPUTests: XCTestCase {
    func testNOPImmediateLoadsAndRegisterTransfers() throws {
        var bus = makeBus(program: [0x00, 0x3E, 0x42, 0x47, 0x78])
        var cpu = makeCPU()

        XCTAssertEqual(try cpu.step(bus: &bus), 1)
        XCTAssertEqual(cpu.registers.pc, 0x0101)
        XCTAssertEqual(try cpu.step(bus: &bus), 2)
        XCTAssertEqual(cpu.registers.a, 0x42)
        XCTAssertEqual(try cpu.step(bus: &bus), 1)
        XCTAssertEqual(cpu.registers.b, 0x42)
        XCTAssertEqual(try cpu.step(bus: &bus), 1)
        XCTAssertEqual(cpu.registers.a, 0x42)
    }

    func testArithmeticFlagsAndMemoryOperand() throws {
        var bus = makeBus(program: [0xC6, 0x0F, 0xCE, 0x01, 0xD6, 0x10, 0x86])
        var cpu = makeCPU(registers: CPURegisters(a: 0x01, f: 0, h: 0xC0, l: 0x00))

        XCTAssertEqual(try cpu.step(bus: &bus), 2)
        XCTAssertEqual(cpu.registers.a, 0x10)
        XCTAssertTrue(cpu.registers.flag(.halfCarry))
        XCTAssertFalse(cpu.registers.flag(.carry))
        XCTAssertEqual(try cpu.step(bus: &bus), 2)
        XCTAssertEqual(cpu.registers.a, 0x11)
        XCTAssertEqual(try cpu.step(bus: &bus), 2)
        XCTAssertEqual(cpu.registers.a, 0x01)
        XCTAssertTrue(cpu.registers.flag(.subtract))
        bus.writeByte(0xFF, at: 0xC000)
        XCTAssertEqual(try cpu.step(bus: &bus), 2)
        XCTAssertEqual(cpu.registers.a, 0x00)
        XCTAssertTrue(cpu.registers.flag(.zero))
    }

    func testINCDECAndSixteenBitArithmetic() throws {
        var bus = makeBus(program: [0x3C, 0x3D, 0x03, 0x09])
        var cpu = makeCPU(registers: CPURegisters(a: 0x0F, f: 0x10, b: 0, c: 0, h: 0, l: 1))

        XCTAssertEqual(try cpu.step(bus: &bus), 1)
        XCTAssertEqual(cpu.registers.a, 0x10)
        XCTAssertTrue(cpu.registers.flag(.halfCarry))
        XCTAssertTrue(cpu.registers.flag(.carry))
        XCTAssertEqual(try cpu.step(bus: &bus), 1)
        XCTAssertEqual(cpu.registers.a, 0x0F)
        XCTAssertEqual(try cpu.step(bus: &bus), 2)
        XCTAssertEqual(cpu.registers.bc, 1)
        XCTAssertEqual(try cpu.step(bus: &bus), 2)
        XCTAssertEqual(cpu.registers.hl, 2)
    }

    func testLogicalAndCompareInstructions() throws {
        var bus = makeBus(program: [0xE6, 0x0F, 0xEE, 0x03, 0xF6, 0x10, 0xFE, 0x10])
        var cpu = makeCPU(registers: CPURegisters(a: 0xF3, f: 0))

        XCTAssertEqual(try cpu.step(bus: &bus), 2)
        XCTAssertEqual(cpu.registers.a, 3)
        XCTAssertTrue(cpu.registers.flag(.halfCarry))
        XCTAssertEqual(try cpu.step(bus: &bus), 2)
        XCTAssertEqual(cpu.registers.a, 0)
        XCTAssertTrue(cpu.registers.flag(.zero))
        XCTAssertEqual(try cpu.step(bus: &bus), 2)
        XCTAssertEqual(cpu.registers.a, 0x10)
        XCTAssertEqual(try cpu.step(bus: &bus), 2)
        XCTAssertEqual(cpu.registers.a, 0x10)
        XCTAssertTrue(cpu.registers.flag(.zero))
        XCTAssertTrue(cpu.registers.flag(.subtract))
    }

    func testConditionalBranchTakenAndNotTakenCycleCounts() throws {
        var bus = makeBus(program: [0x20, 0x02, 0x00, 0x00, 0x28, 0x02])
        var cpu = makeCPU(registers: CPURegisters(f: 0))

        XCTAssertEqual(try cpu.step(bus: &bus), 3)
        XCTAssertEqual(cpu.registers.pc, 0x0104)
        XCTAssertEqual(try cpu.step(bus: &bus), 2)
        XCTAssertEqual(cpu.registers.pc, 0x0106)
    }

    func testSignedRelativeJumpAndSignedStackOffsetFlags() throws {
        var bus = makeBus(program: [0x18, 0xFE, 0xE8, 0xFF])
        var cpu = makeCPU(registers: CPURegisters(sp: 0x0001))
        XCTAssertEqual(try cpu.step(bus: &bus), 3)
        XCTAssertEqual(cpu.registers.pc, 0x0100)
        cpu.registers.pc = 0x0102
        XCTAssertEqual(try cpu.step(bus: &bus), 4)
        XCTAssertEqual(cpu.registers.sp, 0x0000)
        XCTAssertFalse(cpu.registers.flag(.zero))
        XCTAssertFalse(cpu.registers.flag(.subtract))
        XCTAssertTrue(cpu.registers.flag(.halfCarry))
        XCTAssertTrue(cpu.registers.flag(.carry))
    }

    func testCallReturnPushAndPop() throws {
        var bus = makeBus(program: [0xCD, 0x06, 0x01, 0x00, 0x00, 0x00, 0xC5, 0xC1, 0xC9])
        var cpu = makeCPU(registers: CPURegisters(b: 0x12, c: 0x34, sp: 0xD000, pc: 0x0100))

        XCTAssertEqual(try cpu.step(bus: &bus), 6)
        XCTAssertEqual(cpu.registers.pc, 0x0106)
        XCTAssertEqual(cpu.registers.sp, 0xCFFE)
        XCTAssertEqual(bus.readWord(at: 0xCFFE), 0x0103)
        XCTAssertEqual(try cpu.step(bus: &bus), 4)
        XCTAssertEqual(cpu.registers.sp, 0xCFFC)
        XCTAssertEqual(try cpu.step(bus: &bus), 3)
        XCTAssertEqual(cpu.registers.bc, 0x1234)
        XCTAssertEqual(try cpu.step(bus: &bus), 4)
        XCTAssertEqual(cpu.registers.pc, 0x0103)
    }

    func testCBRotateShiftBitResetAndSet() throws {
        var bus = makeBus(program: [0xCB, 0x00, 0xCB, 0x46, 0xCB, 0xC6, 0xCB, 0x86])
        bus.writeByte(0x00, at: 0xC000)
        var cpu = makeCPU(registers: CPURegisters(f: 0, b: 0x81, h: 0xC0, l: 0x00))

        XCTAssertEqual(try cpu.step(bus: &bus), 2)
        XCTAssertEqual(cpu.registers.b, 0x03)
        XCTAssertTrue(cpu.registers.flag(.carry))
        XCTAssertEqual(try cpu.step(bus: &bus), 3)
        XCTAssertTrue(cpu.registers.flag(.zero))
        XCTAssertTrue(cpu.registers.flag(.halfCarry))
        XCTAssertFalse(cpu.registers.flag(.subtract))
        XCTAssertTrue(cpu.registers.flag(.carry))
        XCTAssertEqual(try cpu.step(bus: &bus), 4)
        XCTAssertEqual(bus.readByte(at: 0xC000), 0x01)
        XCTAssertEqual(cpu.registers.b, 0x03)
        XCTAssertEqual(try cpu.step(bus: &bus), 4)
        XCTAssertEqual(bus.readByte(at: 0xC000), 0x00)
        XCTAssertEqual(cpu.registers.b, 0x03)
    }

    func testIndirectMemoryTransfersAndHLPostIncrementDecrement() throws {
        var bus = makeBus(program: [0x02, 0x0A, 0x22, 0x3A])
        bus.writeByte(0x77, at: 0xC021)
        var cpu = makeCPU(registers: CPURegisters(a: 0x5A, b: 0xC0, c: 0x10, h: 0xC0, l: 0x20))

        XCTAssertEqual(try cpu.step(bus: &bus), 2)
        XCTAssertEqual(bus.readByte(at: 0xC010), 0x5A)
        bus.writeByte(0xA5, at: 0xC010)
        XCTAssertEqual(try cpu.step(bus: &bus), 2)
        XCTAssertEqual(cpu.registers.a, 0xA5)
        XCTAssertEqual(try cpu.step(bus: &bus), 2)
        XCTAssertEqual(bus.readByte(at: 0xC020), 0xA5)
        XCTAssertEqual(cpu.registers.hl, 0xC021)
        XCTAssertEqual(try cpu.step(bus: &bus), 2)
        XCTAssertEqual(cpu.registers.a, 0x77)
        XCTAssertEqual(cpu.registers.hl, 0xC020)
    }

    func testConditionalCallReturnAndRestartChangeStackAndProgramCounter() throws {
        var bus = makeBus(program: [0xC4, 0x08, 0x01, 0xC0, 0xFF, 0x00, 0x00, 0x00, 0xC9])
        var cpu = makeCPU(registers: CPURegisters(f: 0x80, sp: 0xD000))

        XCTAssertEqual(try cpu.step(bus: &bus), 3)
        XCTAssertEqual(cpu.registers.pc, 0x0103)
        XCTAssertEqual(cpu.registers.sp, 0xD000)
        cpu.registers.pc = 0x0100
        cpu.registers.f = 0
        XCTAssertEqual(try cpu.step(bus: &bus), 6)
        XCTAssertEqual(cpu.registers.pc, 0x0108)
        XCTAssertEqual(cpu.registers.sp, 0xCFFE)
        XCTAssertEqual(bus.readWord(at: 0xCFFE), 0x0103)
        XCTAssertEqual(try cpu.step(bus: &bus), 4)
        XCTAssertEqual(cpu.registers.pc, 0x0103)
        XCTAssertEqual(cpu.registers.sp, 0xD000)

        bus.writeWord(0x1234, at: 0xD000)
        XCTAssertEqual(try cpu.step(bus: &bus), 5)
        XCTAssertEqual(cpu.registers.pc, 0x1234)
        XCTAssertEqual(cpu.registers.sp, 0xD002)

        var rstBus = makeBus(program: [0xFF])
        var rstCPU = makeCPU(registers: CPURegisters(sp: 0xD000))
        XCTAssertEqual(try rstCPU.step(bus: &rstBus), 4)
        XCTAssertEqual(rstCPU.registers.pc, 0x0038)
        XCTAssertEqual(rstCPU.registers.sp, 0xCFFE)
        XCTAssertEqual(rstBus.readWord(at: 0xCFFE), 0x0101)
    }

    func testDecimalAdjustComplementAndCarryControl() throws {
        var bus = makeBus(program: [0x27, 0x2F, 0x37, 0x3F])
        var cpu = makeCPU(registers: CPURegisters(a: 0x0A, f: 0))

        XCTAssertEqual(try cpu.step(bus: &bus), 1)
        XCTAssertEqual(cpu.registers.a, 0x10)
        cpu.registers.a = 0x55
        XCTAssertEqual(try cpu.step(bus: &bus), 1)
        XCTAssertEqual(cpu.registers.a, 0xAA)
        XCTAssertTrue(cpu.registers.flag(.subtract))
        XCTAssertTrue(cpu.registers.flag(.halfCarry))
        XCTAssertEqual(try cpu.step(bus: &bus), 1)
        XCTAssertTrue(cpu.registers.flag(.carry))
        XCTAssertEqual(try cpu.step(bus: &bus), 1)
        XCTAssertFalse(cpu.registers.flag(.carry))
    }

    func testHALTAndInterruptEnableDelay() throws {
        var bus = makeBus(program: [0x76, 0xFB, 0x00, 0xF3])
        var cpu = makeCPU()

        XCTAssertEqual(try cpu.step(bus: &bus), 1)
        XCTAssertTrue(cpu.isHalted)
        XCTAssertEqual(try cpu.step(bus: &bus), 1)
        XCTAssertEqual(cpu.registers.pc, 0x0101)

        bus.writeByte(1, at: 0xFFFF)
        bus.writeByte(1, at: 0xFF0F)
        XCTAssertEqual(try cpu.step(bus: &bus), 1)
        XCTAssertFalse(cpu.isHalted)
        XCTAssertEqual(cpu.registers.pc, 0x0102)
        XCTAssertEqual(try cpu.step(bus: &bus), 1)
        XCTAssertTrue(cpu.interruptMasterEnable)
        XCTAssertEqual(try cpu.step(bus: &bus), 5)
        XCTAssertEqual(cpu.registers.pc, 0x0040)
        XCTAssertFalse(cpu.interruptMasterEnable)
    }

    func testSTOPEntersStoppedStateAndWakesForPendingInterrupt() throws {
        var bus = makeBus(program: [0x10, 0x00, 0x00])
        var cpu = makeCPU()

        XCTAssertEqual(try cpu.step(bus: &bus), 1)
        XCTAssertTrue(cpu.isStopped)
        XCTAssertEqual(cpu.registers.pc, 0x0102)
        XCTAssertEqual(try cpu.step(bus: &bus), 1)
        XCTAssertEqual(cpu.registers.pc, 0x0102)

        bus.writeByte(1, at: 0xFFFF)
        bus.writeByte(1, at: 0xFF0F)
        XCTAssertEqual(try cpu.step(bus: &bus), 1)
        XCTAssertFalse(cpu.isStopped)
        XCTAssertEqual(cpu.registers.pc, 0x0103)
    }

    func testHaltBugSuppressesOnlyTheNextOpcodeFetchIncrement() throws {
        var bus = makeBus(program: [0x76, 0x04, 0x00])
        bus.writeByte(1, at: 0xFFFF)
        bus.writeByte(1, at: 0xFF0F)
        var cpu = makeCPU(registers: CPURegisters(b: 0))

        XCTAssertEqual(try cpu.step(bus: &bus), 1)
        XCTAssertFalse(cpu.isHalted)
        XCTAssertEqual(cpu.registers.pc, 0x0101)
        XCTAssertEqual(try cpu.step(bus: &bus), 1)
        XCTAssertEqual(cpu.registers.b, 1)
        XCTAssertEqual(cpu.registers.pc, 0x0101)
        XCTAssertEqual(try cpu.step(bus: &bus), 1)
        XCTAssertEqual(cpu.registers.pc, 0x0102)
    }

    func testDIAndRETI() throws {
        var bus = makeBus(program: [0xFB, 0x00, 0xF3, 0xD9])
        var cpu = makeCPU(registers: CPURegisters(sp: 0xD000))
        XCTAssertEqual(try cpu.step(bus: &bus), 1)
        XCTAssertEqual(try cpu.step(bus: &bus), 1)
        XCTAssertTrue(cpu.interruptMasterEnable)
        XCTAssertEqual(try cpu.step(bus: &bus), 1)
        XCTAssertFalse(cpu.interruptMasterEnable)
        bus.writeWord(0x1234, at: 0xD000)
        cpu.registers.sp = 0xD000
        XCTAssertEqual(try cpu.step(bus: &bus), 4)
        XCTAssertEqual(cpu.registers.pc, 0x1234)
        XCTAssertTrue(cpu.interruptMasterEnable)
    }

    func testIllegalOpcodeReportsOpcodeAndFetchAddress() {
        var bus = makeBus(program: [0xD3])
        var cpu = makeCPU()
        XCTAssertThrowsError(try cpu.step(bus: &bus)) { error in
            XCTAssertEqual(error as? CPUError, .unsupportedOpcode(value: 0xD3, programCounter: 0x0100))
        }
    }

    func testAllLegalBaseOpcodesAndCBOpcodesDecode() throws {
        let illegal: Set<UInt8> = [0xD3, 0xDB, 0xDD, 0xE3, 0xE4, 0xEB, 0xEC, 0xED, 0xF4, 0xFC, 0xFD]
        for value in 0...255 {
            let opcode = UInt8(value)
            var bus = makeBus(program: [opcode, 0, 0])
            var cpu = makeCPU(registers: CPURegisters(h: 0xC0, l: 0x00, sp: 0xD000, pc: 0x0100))
            if illegal.contains(opcode) {
                XCTAssertThrowsError(try cpu.step(bus: &bus), "Expected illegal opcode \(value)")
            } else {
                XCTAssertNoThrow(try cpu.step(bus: &bus), "Legal base opcode \(value) should decode")
            }

            var cbBus = makeBus(program: [0xCB, opcode])
            var cbCPU = makeCPU(registers: CPURegisters(h: 0xC0, l: 0x00, sp: 0xD000, pc: 0x0100))
            XCTAssertNoThrow(try cbCPU.step(bus: &cbBus), "CB opcode \(value) should decode")
        }
    }

    func testRegisterALUOpcodeGroupsProduceExpectedResultsAndFlags() throws {
        let cases: [
            (
                name: String,
                opcode: UInt8,
                a: UInt8,
                b: UInt8,
                f: UInt8,
                expectedA: UInt8,
                expectedF: UInt8
            )
        ] = [
            ("ADD", 0x80, 0x0F, 0x01, 0x00, 0x10, 0x20),
            ("ADC", 0x88, 0xFF, 0x00, 0x10, 0x00, 0xB0),
            ("SUB", 0x90, 0x10, 0x01, 0x00, 0x0F, 0x60),
            ("SBC", 0x98, 0x10, 0x00, 0x10, 0x0F, 0x60),
            ("AND", 0xA0, 0xF0, 0x0F, 0x00, 0x00, 0xA0),
            ("XOR", 0xA8, 0xF0, 0xF0, 0x00, 0x00, 0x80),
            ("OR",  0xB0, 0x80, 0x01, 0x00, 0x81, 0x00),
            ("CP",  0xB8, 0x10, 0x10, 0x00, 0x10, 0xC0)
        ]
        for test in cases {
            var bus = makeBus(program: [test.opcode])
            var cpu = makeCPU(
                registers: CPURegisters(
                    a: test.a,
                    f: test.f,
                    b: test.b
                )
            )
            XCTAssertEqual(
                try cpu.step(bus: &bus),
                1,
                "\(test.name): incorrect machine cycles"
            )
            XCTAssertEqual(
                cpu.registers.a,
                test.expectedA,
                "\(test.name): incorrect accumulator result"
            )
            XCTAssertEqual(
                cpu.registers.f,
                test.expectedF,
                "\(test.name): incorrect flags"
            )
            XCTAssertEqual(
                cpu.registers.pc,
                0x0101,
                "\(test.name): incorrect program counter"
            )
        }
    }

    func testCBRotateAndShiftRegisterOperations() throws {
        let cases: [
            (
                name: String,
                opcode: UInt8,
                initialB: UInt8,
                initialFlags: UInt8,
                expectedB: UInt8,
                expectedFlags: UInt8
            )
        ] = [
            ("RL B",   0x10, 0x80, 0x10, 0x01, 0x10),
            ("RR B",   0x18, 0x01, 0x10, 0x80, 0x10),
            ("SLA B",  0x20, 0x80, 0x00, 0x00, 0x90),
            ("SRA B",  0x28, 0x81, 0x00, 0xC0, 0x10),
            ("SWAP B", 0x30, 0xF0, 0x00, 0x0F, 0x00),
            ("SRL B",  0x38, 0x01, 0x00, 0x00, 0x90)
        ]
        for test in cases {
            var bus = makeBus(program: [0xCB, test.opcode])
            var cpu = makeCPU(
                registers: CPURegisters(
                    f: test.initialFlags,
                    b: test.initialB
                )
            )
            XCTAssertEqual(
                try cpu.step(bus: &bus),
                2,
                "\(test.name): incorrect machine cycles"
            )
            XCTAssertEqual(
                cpu.registers.b,
                test.expectedB,
                "\(test.name): incorrect register result"
            )
            XCTAssertEqual(
                cpu.registers.f,
                test.expectedFlags,
                "\(test.name): incorrect flags"
            )
            XCTAssertEqual(
                cpu.registers.pc,
                0x0102,
                "\(test.name): incorrect program counter"
            )
        }
    }

    func testImmediateALUOpcodeGroupsProduceExpectedResultsAndFlags() throws {
        let cases: [
            (
                name: String,
                opcode: UInt8,
                a: UInt8,
                f: UInt8,
                immediate: UInt8,
                expectedA: UInt8,
                expectedF: UInt8
            )
        ] = [
            ("ADD d8", 0xC6, 0x0F, 0x00, 0x01, 0x10, 0x20),
            ("ADC d8", 0xCE, 0xFF, 0x10, 0x00, 0x00, 0xB0),
            ("SUB d8", 0xD6, 0x10, 0x00, 0x01, 0x0F, 0x60),
            ("SBC d8", 0xDE, 0x10, 0x10, 0x00, 0x0F, 0x60),
            ("AND d8", 0xE6, 0xF0, 0x00, 0x0F, 0x00, 0xA0),
            ("XOR d8", 0xEE, 0xF0, 0x00, 0xF0, 0x00, 0x80),
            ("OR d8",  0xF6, 0x80, 0x00, 0x01, 0x81, 0x00),
            ("CP d8",  0xFE, 0x10, 0x00, 0x10, 0x10, 0xC0)
        ]
        for test in cases {
            var bus = makeBus(program: [test.opcode, test.immediate])
            var cpu = makeCPU(
                registers: CPURegisters(a: test.a, f: test.f)
            )
            XCTAssertEqual(
                try cpu.step(bus: &bus),
                2,
                "\(test.name): incorrect machine cycles"
            )
            XCTAssertEqual(cpu.registers.a, test.expectedA, "\(test.name): incorrect A")
            XCTAssertEqual(cpu.registers.f, test.expectedF, "\(test.name): incorrect flags")
            XCTAssertEqual(cpu.registers.pc, 0x0102, "\(test.name): incorrect PC")
        }
    }

    func testSixteenBitImmediateLoadsAndPairIncrementDecrement() throws {
        var bus = makeBus(program: [
            0x01, 0x34, 0x12,
            0x11, 0x78, 0x56,
            0x21, 0xBC, 0x9A,
            0x31, 0x00, 0xD0,
            0x03,
            0x1B,
            0x23,
            0x3B
        ])
        var cpu = makeCPU()
        XCTAssertEqual(try cpu.step(bus: &bus), 3)
        XCTAssertEqual(cpu.registers.bc, 0x1234)
        XCTAssertEqual(try cpu.step(bus: &bus), 3)
        XCTAssertEqual(cpu.registers.de, 0x5678)
        XCTAssertEqual(try cpu.step(bus: &bus), 3)
        XCTAssertEqual(cpu.registers.hl, 0x9ABC)
        XCTAssertEqual(try cpu.step(bus: &bus), 3)
        XCTAssertEqual(cpu.registers.sp, 0xD000)
        let flagsBeforePairOperations = cpu.registers.f
        XCTAssertEqual(try cpu.step(bus: &bus), 2)
        XCTAssertEqual(cpu.registers.bc, 0x1235)
        XCTAssertEqual(cpu.registers.f, flagsBeforePairOperations)
        XCTAssertEqual(try cpu.step(bus: &bus), 2)
        XCTAssertEqual(cpu.registers.de, 0x5677)
        XCTAssertEqual(cpu.registers.f, flagsBeforePairOperations)
        XCTAssertEqual(try cpu.step(bus: &bus), 2)
        XCTAssertEqual(cpu.registers.hl, 0x9ABD)
        XCTAssertEqual(cpu.registers.f, flagsBeforePairOperations)
        XCTAssertEqual(try cpu.step(bus: &bus), 2)
        XCTAssertEqual(cpu.registers.sp, 0xCFFF)
        XCTAssertEqual(cpu.registers.f, flagsBeforePairOperations)
    }

    func testAccumulatorRotateInstructionsProduceExpectedResultsAndFlags() throws {
        let cases: [
            (
                name: String,
                opcode: UInt8,
                initialA: UInt8,
                initialFlags: UInt8,
                expectedA: UInt8,
                expectedFlags: UInt8
            )
        ] = [
            ("RLCA", 0x07, 0x80, 0x00, 0x01, 0x10),
            ("RRCA", 0x0F, 0x01, 0x00, 0x80, 0x10),
            ("RLA",  0x17, 0x80, 0x10, 0x01, 0x10),
            ("RRA",  0x1F, 0x01, 0x10, 0x80, 0x10)
        ]
        for test in cases {
            var bus = makeBus(program: [test.opcode])
            var cpu = makeCPU(
                registers: CPURegisters(a: test.initialA, f: test.initialFlags)
            )
            XCTAssertEqual(
                try cpu.step(bus: &bus),
                1,
                "\(test.name): incorrect machine cycles"
            )
            XCTAssertEqual(cpu.registers.a, test.expectedA, "\(test.name): incorrect A")
            XCTAssertEqual(cpu.registers.f, test.expectedFlags, "\(test.name): incorrect flags")
            XCTAssertEqual(cpu.registers.pc, 0x0101, "\(test.name): incorrect PC")
        }
    }

    func testHighMemoryAndAbsoluteAddressTransfers() throws {
        var bus = makeBus(program: [
            0xE0, 0x42,
            0xE2,
            0xEA, 0x00, 0xC0,
            0xF0, 0x42,
            0xF2,
            0xFA, 0x00, 0xC0
        ])
        var cpu = makeCPU(
            registers: CPURegisters(
                a: 0x5A,
                c: 0x43,
                sp: 0xD000
            )
        )
        XCTAssertEqual(try cpu.step(bus: &bus), 3)
        XCTAssertEqual(bus.readByte(at: 0xFF42), 0x5A)
        cpu.registers.a = 0xA5
        XCTAssertEqual(try cpu.step(bus: &bus), 2)
        XCTAssertEqual(bus.readByte(at: 0xFF43), 0xA5)
        cpu.registers.a = 0x3C
        XCTAssertEqual(try cpu.step(bus: &bus), 4)
        XCTAssertEqual(bus.readByte(at: 0xC000), 0x3C)
        cpu.registers.a = 0
        XCTAssertEqual(try cpu.step(bus: &bus), 3)
        XCTAssertEqual(cpu.registers.a, 0x5A)
        XCTAssertEqual(try cpu.step(bus: &bus), 2)
        XCTAssertEqual(cpu.registers.a, 0xA5)
        XCTAssertEqual(try cpu.step(bus: &bus), 4)
        XCTAssertEqual(cpu.registers.a, 0x3C)
        XCTAssertEqual(
            cpu.registers.pc,
            0x010C,
            "Program counter should advance past all 12 instruction bytes"
        )
    }

    func testAbsoluteSPStoreAndIndirectHLControlTransfers() throws {
        var bus = makeBus(program: [
            0x08, 0x00, 0xC0,
            0xF9,
            0xE9
        ])
        var cpu = makeCPU(
            registers: CPURegisters(
                h: 0xC1,
                l: 0x23,
                sp: 0xBEEF
            )
        )
        XCTAssertEqual(try cpu.step(bus: &bus), 5)
        XCTAssertEqual(bus.readWord(at: 0xC000), 0xBEEF)
        XCTAssertEqual(cpu.registers.pc, 0x0103)
        XCTAssertEqual(try cpu.step(bus: &bus), 2)
        XCTAssertEqual(cpu.registers.sp, 0xC123)
        XCTAssertEqual(cpu.registers.pc, 0x0104)
        XCTAssertEqual(try cpu.step(bus: &bus), 1)
        XCTAssertEqual(cpu.registers.pc, 0xC123)
    }

    func testPushAndPopAllRegisterPairs() throws {
        var bus = makeBus(program: [
            0xC5, 0xC1,
            0xD5, 0xD1,
            0xE5, 0xE1,
            0xF5, 0xF1
        ])
        var cpu = makeCPU(
            registers: CPURegisters(
                a: 0xDE,
                f: 0xB0,
                b: 0x12,
                c: 0x34,
                d: 0x56,
                e: 0x78,
                h: 0x9A,
                l: 0xBC,
                sp: 0xD000
            )
        )
        let expectedPairs: [(UInt16, String)] = [
            (0x1234, "BC"),
            (0x5678, "DE"),
            (0x9ABC, "HL"),
            (0xDEB0, "AF")
        ]
        for (expectedValue, name) in expectedPairs {
            let pushCycles = try cpu.step(bus: &bus)
            XCTAssertEqual(pushCycles, 4, "\(name): PUSH cycles")
            XCTAssertEqual(cpu.registers.sp, 0xCFFE)
            XCTAssertEqual(
                bus.readWord(at: 0xCFFE),
                expectedValue,
                "\(name): value written to stack"
            )
            let popCycles = try cpu.step(bus: &bus)
            XCTAssertEqual(popCycles, 3, "\(name): POP cycles")
            XCTAssertEqual(cpu.registers.sp, 0xD000)
            switch name {
            case "BC":
                XCTAssertEqual(cpu.registers.bc, expectedValue)
            case "DE":
                XCTAssertEqual(cpu.registers.de, expectedValue)
            case "HL":
                XCTAssertEqual(cpu.registers.hl, expectedValue)
            case "AF":
                XCTAssertEqual(cpu.registers.af, expectedValue)
            default:
                XCTFail("Unexpected register pair")
            }
        }
        var afBus = makeBus(program: [0xF1])
        afBus.writeWord(0xDEBF, at: 0xC000)
        var afCPU = makeCPU(
            registers: CPURegisters(sp: 0xC000)
        )
        XCTAssertEqual(try afCPU.step(bus: &afBus), 3)
        XCTAssertEqual(afCPU.registers.a, 0xDE)
        XCTAssertEqual(afCPU.registers.f, 0xB0)
        XCTAssertEqual(afCPU.registers.sp, 0xC002)
    }

    func testConditionalJumpCallAndReturnOutcomes() throws {
        let jumpCases: [
            (name: String, opcode: UInt8, flags: UInt8, taken: Bool)
        ] = [
            ("JP NZ taken", 0xC2, 0x00, true),
            ("JP NZ not taken", 0xC2, 0x80, false),
            ("JP Z taken", 0xCA, 0x80, true),
            ("JP Z not taken", 0xCA, 0x00, false),
            ("JP NC taken", 0xD2, 0x00, true),
            ("JP NC not taken", 0xD2, 0x10, false),
            ("JP C taken", 0xDA, 0x10, true),
            ("JP C not taken", 0xDA, 0x00, false)
        ]
        for test in jumpCases {
            var bus = makeBus(program: [test.opcode, 0x34, 0x12])
            var cpu = makeCPU(registers: CPURegisters(f: test.flags))
            let cycles = try cpu.step(bus: &bus)
            XCTAssertEqual(cycles, test.taken ? 4 : 3, test.name)
            XCTAssertEqual(
                cpu.registers.pc,
                test.taken ? 0x1234 : 0x0103,
                test.name
            )
        }
        let callCases: [
            (name: String, opcode: UInt8, flags: UInt8, taken: Bool)
        ] = [
            ("CALL NZ taken", 0xC4, 0x00, true),
            ("CALL NZ not taken", 0xC4, 0x80, false),
            ("CALL Z taken", 0xCC, 0x80, true),
            ("CALL Z not taken", 0xCC, 0x00, false),
            ("CALL NC taken", 0xD4, 0x00, true),
            ("CALL NC not taken", 0xD4, 0x10, false),
            ("CALL C taken", 0xDC, 0x10, true),
            ("CALL C not taken", 0xDC, 0x00, false)
        ]
        for test in callCases {
            var bus = makeBus(program: [test.opcode, 0x34, 0x12])
            var cpu = makeCPU(
                registers: CPURegisters(f: test.flags, sp: 0xD000)
            )
            let cycles = try cpu.step(bus: &bus)
            XCTAssertEqual(cycles, test.taken ? 6 : 3, test.name)
            if test.taken {
                XCTAssertEqual(cpu.registers.pc, 0x1234, test.name)
                XCTAssertEqual(cpu.registers.sp, 0xCFFE, test.name)
                XCTAssertEqual(bus.readWord(at: 0xCFFE), 0x0103, test.name)
            } else {
                XCTAssertEqual(cpu.registers.pc, 0x0103, test.name)
                XCTAssertEqual(cpu.registers.sp, 0xD000, test.name)
            }
        }
        let returnCases: [
            (name: String, opcode: UInt8, flags: UInt8, taken: Bool)
        ] = [
            ("RET NZ taken", 0xC0, 0x00, true),
            ("RET NZ not taken", 0xC0, 0x80, false),
            ("RET Z taken", 0xC8, 0x80, true),
            ("RET Z not taken", 0xC8, 0x00, false),
            ("RET NC taken", 0xD0, 0x00, true),
            ("RET NC not taken", 0xD0, 0x10, false),
            ("RET C taken", 0xD8, 0x10, true),
            ("RET C not taken", 0xD8, 0x00, false)
        ]
        for test in returnCases {
            var bus = makeBus(program: [test.opcode])
            bus.writeWord(0x4567, at: 0xC000)
            var cpu = makeCPU(
                registers: CPURegisters(f: test.flags, sp: 0xC000)
            )
            let cycles = try cpu.step(bus: &bus)
            XCTAssertEqual(cycles, test.taken ? 5 : 2, test.name)
            XCTAssertEqual(
                cpu.registers.pc,
                test.taken ? 0x4567 : 0x0101,
                test.name
            )
            XCTAssertEqual(
                cpu.registers.sp,
                test.taken ? 0xC002 : 0xC000,
                test.name
            )
        }
    }

    private func makeCPU(registers: CPURegisters = CPURegisters()) -> LR35902CPU {
        LR35902CPU(registers: registers)
    }

    private func makeBus(program: [UInt8]) -> MemoryBus {
        var rom = Data(repeating: 0, count: 0x8000)
        for (index, byte) in program.enumerated() {
            rom[0x0100 + index] = byte
        }
        return MemoryBus(rom: rom)
    }
}
