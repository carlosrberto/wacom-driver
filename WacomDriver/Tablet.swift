import Foundation

/// Tablet description, taken from the device's HID report descriptor.
enum Tablet {
    static let vendorID = 0x056A
    static let productID = 0x0376
    static let penReportID: UInt8 = 0x10
    static let padReportID: UInt8 = 0x11
    /// The buttons on the tablet itself.
    static let buttonCount = 4
    static let maxX = 15200.0
    static let maxY = 9500.0
    static let unitsPerMM = 100.0
    /// Feature report that selects the reporting mode; 2 = full pen reports.
    static let modeReportID: CFIndex = 2
    static let penMode: UInt8 = 2
}

struct PenReport {
    var tip: Bool
    var lowerButton: Bool
    var upperButton: Bool
    var inRange: Bool
    var x: Double
    var y: Double

    init?(_ b: UnsafeBufferPointer<UInt8>) {
        guard b.count >= 8, b[0] == Tablet.penReportID else { return nil }
        let flags = b[1]
        tip = flags & 0x01 != 0
        lowerButton = flags & 0x02 != 0
        upperButton = flags & 0x04 != 0
        inRange = flags & 0x20 != 0
        x = Double(Int(b[2]) | Int(b[3]) << 8 | Int(b[4]) << 16)
        y = Double(Int(b[5]) | Int(b[6]) << 8 | Int(b[7]) << 16)
    }
}

/// The tablet's own buttons: one bit each, set while the button is down.
struct PadReport {
    var buttons: UInt8

    init?(_ b: UnsafeBufferPointer<UInt8>) {
        guard b.count >= 2, b[0] == Tablet.padReportID else { return nil }
        buttons = b[1] & 0x0F
    }
}

func log(_ message: String) {
    FileHandle.standardError.write((message + "\n").data(using: .utf8)!)
}
