import XCTest
@testable import ZBoy

final class CPURegistersTests: XCTestCase {
    func testIndividualRegistersStoreValues() {
        var registers = CPURegisters(a: 1, f: 2, b: 3, c: 4, d: 5, e: 6, h: 7, l: 8, sp: 9, pc: 10)
        XCTAssertEqual(registers.a, 1)
        XCTAssertEqual(registers.f, 0)
        XCTAssertEqual(registers.b, 3)
        XCTAssertEqual(registers.c, 4)
        XCTAssertEqual(registers.d, 5)
        XCTAssertEqual(registers.e, 6)
        XCTAssertEqual(registers.h, 7)
        XCTAssertEqual(registers.l, 8)
        XCTAssertEqual(registers.sp, 9)
        XCTAssertEqual(registers.pc, 10)

        registers.a = 0xA1
        registers.b = 0xB2
        registers.c = 0xC3
        registers.d = 0xD4
        registers.e = 0xE5
        registers.h = 0xF6
        registers.l = 0x17
        registers.sp = 0x2345
        registers.pc = 0x6789
        XCTAssertEqual(registers.a, 0xA1)
        XCTAssertEqual(registers.b, 0xB2)
        XCTAssertEqual(registers.c, 0xC3)
        XCTAssertEqual(registers.d, 0xD4)
        XCTAssertEqual(registers.e, 0xE5)
        XCTAssertEqual(registers.h, 0xF6)
        XCTAssertEqual(registers.l, 0x17)
        XCTAssertEqual(registers.sp, 0x2345)
        XCTAssertEqual(registers.pc, 0x6789)
    }

    func testRegisterPairConversionsPreserveHighLowByteOrder() {
        var registers = CPURegisters(a: 0, f: 0, b: 0, c: 0, d: 0, e: 0, h: 0, l: 0)
        registers.af = 0x12FF
        registers.bc = 0x3456
        registers.de = 0x789A
        registers.hl = 0xBCDE
        XCTAssertEqual(registers.a, 0x12)
        XCTAssertEqual(registers.f, 0xF0)
        XCTAssertEqual(registers.b, 0x34)
        XCTAssertEqual(registers.c, 0x56)
        XCTAssertEqual(registers.d, 0x78)
        XCTAssertEqual(registers.e, 0x9A)
        XCTAssertEqual(registers.h, 0xBC)
        XCTAssertEqual(registers.l, 0xDE)
        XCTAssertEqual(registers.af, 0x12F0)
        XCTAssertEqual(registers.bc, 0x3456)
        XCTAssertEqual(registers.de, 0x789A)
        XCTAssertEqual(registers.hl, 0xBCDE)
    }

    func testFlagHelpersSetAndClearEveryFlag() {
        var registers = CPURegisters(f: 0)
        for flag in CPUFlag.allCases {
            registers.setFlag(flag, to: true)
            XCTAssertTrue(registers.flag(flag))
            registers.setFlag(flag, to: false)
            XCTAssertFalse(registers.flag(flag))
        }
    }

    func testFLowerNibbleIsAlwaysMasked() {
        var registers = CPURegisters(f: 0xFF)
        XCTAssertEqual(registers.f, 0xF0)
        registers.f = 0x0F
        XCTAssertEqual(registers.f, 0)
        registers.setFlags(zero: true, carry: true)
        XCTAssertEqual(registers.f & 0x0F, 0)
    }

    func testDMGPostBootDefaults() {
        let registers = CPURegisters()
        XCTAssertEqual(registers.af, 0x01B0)
        XCTAssertEqual(registers.bc, 0x0013)
        XCTAssertEqual(registers.de, 0x00D8)
        XCTAssertEqual(registers.hl, 0x014D)
        XCTAssertEqual(registers.sp, 0xFFFE)
        XCTAssertEqual(registers.pc, 0x0100)
    }
}
