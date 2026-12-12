import XCTest
@testable import ZBoy

final class MemoryBusTests: XCTestCase {
    func testROMReadsAndIgnoresWrites() {
        var rom = Data(repeating: 0, count: 0x8000)
        rom[0] = 0x12
        rom[0x7FFF] = 0x34
        var bus = MemoryBus(rom: rom)

        XCTAssertEqual(bus.readByte(at: 0x0000), 0x12)
        XCTAssertEqual(bus.readByte(at: 0x7FFF), 0x34)
        bus.writeByte(0xFF, at: 0x0000)
        XCTAssertEqual(bus.readByte(at: 0x0000), 0x12)
        XCTAssertEqual(bus.readByte(at: 0x4000), 0)
    }

    func testVRAMWorkRAMAndOAMReadsAndWrites() {
        var bus = MemoryBus()
        for address: UInt16 in [0x8000, 0x9FFF, 0xC000, 0xDFFF, 0xFE00, 0xFE9F] {
            bus.writeByte(0x5A, at: address)
            XCTAssertEqual(bus.readByte(at: address), 0x5A)
        }
    }

    func testEchoRAMMirrorsWorkRAMInBothDirections() {
        var bus = MemoryBus()
        bus.writeByte(0xA5, at: 0xC123)
        XCTAssertEqual(bus.readByte(at: 0xE123), 0xA5)
        bus.writeByte(0x3C, at: 0xFDFF)
        XCTAssertEqual(bus.readByte(at: 0xDDFF), 0x3C)
    }

    func testUnusableMemoryAlwaysReadsFFAndIgnoresWrites() {
        var bus = MemoryBus()
        for address: UInt16 in [0xFEA0, 0xFEB0, 0xFEFF] {
            bus.writeByte(0x00, at: address)
            XCTAssertEqual(bus.readByte(at: address), 0xFF)
        }
    }

    func testExternalRAMIOHighRAMAndInterruptRegistersAreAccessible() {
        var bus = MemoryBus()
        bus.writeByte(0x21, at: 0xA000)
        bus.writeByte(0x43, at: 0xBFFF)
        bus.writeByte(0x65, at: 0xFF00)
        bus.writeByte(0x87, at: 0xFF0F)
        bus.writeByte(0xA9, at: 0xFF80)
        bus.writeByte(0xCB, at: 0xFFFE)
        bus.writeByte(0xED, at: 0xFFFF)

        XCTAssertEqual(bus.readByte(at: 0xA000), 0x21)
        XCTAssertEqual(bus.readByte(at: 0xBFFF), 0x43)
        XCTAssertEqual(bus.readByte(at: 0xFF00), 0x65)
        XCTAssertEqual(bus.readByte(at: 0xFF0F), 0x87)
        XCTAssertEqual(bus.readByte(at: 0xFF80), 0xA9)
        XCTAssertEqual(bus.readByte(at: 0xFFFE), 0xCB)
        XCTAssertEqual(bus.readByte(at: 0xFFFF), 0xED)
    }

    func testWordOperationsAreLittleEndianAndWrapAtAddressBoundary() {
        var rom = Data(repeating: 0, count: 0x8000)
        rom[0] = 0x56
        var bus = MemoryBus(rom: rom)
        bus.writeWord(0x1234, at: 0xC000)
        XCTAssertEqual(bus.readByte(at: 0xC000), 0x34)
        XCTAssertEqual(bus.readByte(at: 0xC001), 0x12)
        XCTAssertEqual(bus.readWord(at: 0xC000), 0x1234)

        bus.writeByte(0x78, at: 0xFFFF)
        XCTAssertEqual(bus.readWord(at: 0xFFFF), 0x5678)
    }
}
