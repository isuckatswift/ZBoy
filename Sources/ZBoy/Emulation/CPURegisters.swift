import Foundation

enum CPUFlag: UInt8, CaseIterable {
    case zero = 0x80
    case subtract = 0x40
    case halfCarry = 0x20
    case carry = 0x10
}

struct CPURegisters: Equatable {
    var a: UInt8 = 0x01
    var f: UInt8 = 0xB0 {
        didSet { f &= 0xF0 }
    }
    var b: UInt8 = 0x00
    var c: UInt8 = 0x13
    var d: UInt8 = 0x00
    var e: UInt8 = 0xD8
    var h: UInt8 = 0x01
    var l: UInt8 = 0x4D
    var sp: UInt16 = 0xFFFE
    var pc: UInt16 = 0x0100

    init(
        a: UInt8 = 0x01,
        f: UInt8 = 0xB0,
        b: UInt8 = 0x00,
        c: UInt8 = 0x13,
        d: UInt8 = 0x00,
        e: UInt8 = 0xD8,
        h: UInt8 = 0x01,
        l: UInt8 = 0x4D,
        sp: UInt16 = 0xFFFE,
        pc: UInt16 = 0x0100
    ) {
        self.a = a
        self.f = f & 0xF0
        self.b = b
        self.c = c
        self.d = d
        self.e = e
        self.h = h
        self.l = l
        self.sp = sp
        self.pc = pc
    }

    var af: UInt16 {
        get { UInt16(a) << 8 | UInt16(f & 0xF0) }
        set {
            a = UInt8(newValue >> 8)
            f = UInt8(truncatingIfNeeded: newValue) & 0xF0
        }
    }

    var bc: UInt16 {
        get { UInt16(b) << 8 | UInt16(c) }
        set {
            b = UInt8(newValue >> 8)
            c = UInt8(truncatingIfNeeded: newValue)
        }
    }

    var de: UInt16 {
        get { UInt16(d) << 8 | UInt16(e) }
        set {
            d = UInt8(newValue >> 8)
            e = UInt8(truncatingIfNeeded: newValue)
        }
    }

    var hl: UInt16 {
        get { UInt16(h) << 8 | UInt16(l) }
        set {
            h = UInt8(newValue >> 8)
            l = UInt8(truncatingIfNeeded: newValue)
        }
    }

    func flag(_ flag: CPUFlag) -> Bool {
        f & flag.rawValue != 0
    }

    mutating func setFlag(_ flag: CPUFlag, to isSet: Bool) {
        if isSet {
            f |= flag.rawValue
        } else {
            f &= ~flag.rawValue
        }
        f &= 0xF0
    }

    mutating func setFlags(zero: Bool? = nil, subtract: Bool? = nil, halfCarry: Bool? = nil, carry: Bool? = nil) {
        if let zero { setFlag(.zero, to: zero) }
        if let subtract { setFlag(.subtract, to: subtract) }
        if let halfCarry { setFlag(.halfCarry, to: halfCarry) }
        if let carry { setFlag(.carry, to: carry) }
    }
}
