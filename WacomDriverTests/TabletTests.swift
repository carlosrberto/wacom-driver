import CoreGraphics
import XCTest

final class PenReportTests: XCTestCase {
    private func parse(_ bytes: [UInt8]) -> PenReport? {
        bytes.withUnsafeBufferPointer { PenReport($0) }
    }

    /// Bytes captured from a real Intuos BT S with the tip pressed.
    func testParsesACapturedReport() throws {
        let report = try XCTUnwrap(parse([0x10, 0x61, 0xcf, 0x1f, 0x00, 0x46, 0x11, 0x00, 0x19, 0x00]))
        XCTAssertEqual(report.x, 8143)
        XCTAssertEqual(report.y, 4422)
        XCTAssertTrue(report.tip)
        XCTAssertTrue(report.inRange)
        XCTAssertFalse(report.lowerButton)
        XCTAssertFalse(report.upperButton)
    }

    func testReadsTheButtonBits() throws {
        let report = try XCTUnwrap(parse([0x10, 0x26, 0, 0, 0, 0, 0, 0]))
        XCTAssertFalse(report.tip)
        XCTAssertTrue(report.lowerButton)
        XCTAssertTrue(report.upperButton)
        XCTAssertTrue(report.inRange)
    }

    func testReadsAllThreeCoordinateBytes() throws {
        let report = try XCTUnwrap(parse([0x10, 0x20, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06]))
        XCTAssertEqual(report.x, 0x030201)
        XCTAssertEqual(report.y, 0x060504)
    }

    func testIgnoresOtherReportsAndShortOnes() {
        XCTAssertNil(parse([0x11, 0x01, 0, 0, 0, 0, 0, 0]))
        XCTAssertNil(parse([0x10, 0x20, 0, 0]))
        XCTAssertNil(parse([]))
    }
}

final class ScreensTests: XCTestCase {
    /// An ultrawide main display with a laptop display to its left, lower down.
    private let twoDisplays = [
        CGRect(x: 0, y: 0, width: 3440, height: 1440),
        CGRect(x: -1728, y: 323, width: 1728, height: 1117),
    ]

    func testTabletSpansAllDisplays() {
        let centre = Screens.map(x: Tablet.maxX / 2, y: Tablet.maxY / 2, displays: twoDisplays)
        XCTAssertEqual(centre, CGPoint(x: 856, y: 720))
        XCTAssertEqual(Screens.combinedArea(of: twoDisplays), CGRect(x: -1728, y: 0, width: 5168, height: 1440))
    }

    func testAPointInAGapSnapsToTheNearestDisplay() {
        // The tablet's top-left corner is above the laptop display.
        XCTAssertEqual(Screens.map(x: 0, y: 0, displays: twoDisplays), CGPoint(x: -1728, y: 323))
    }

    func testTheFarCornerStaysOnADisplay() {
        let corner = Screens.map(x: Tablet.maxX, y: Tablet.maxY, displays: twoDisplays)
        XCTAssertEqual(corner, CGPoint(x: 3439, y: 1439))
    }

    func testASingleDisplayUsesTheWholeTablet() {
        let laptop = [CGRect(x: 0, y: 0, width: 1728, height: 1117)]
        XCTAssertEqual(Screens.map(x: Tablet.maxX / 2, y: Tablet.maxY / 2, displays: laptop), CGPoint(x: 864, y: 558.5))
        XCTAssertEqual(Screens.map(x: 0, y: 0, displays: laptop), .zero)
    }
}

final class SettingsTests: XCTestCase {
    func testMissingKeysKeepTheirDefaults() throws {
        let saved = try JSONDecoder().decode(Settings.self, from: Data(#"{"scrollSpeed": 80}"#.utf8))
        var expected = Settings()
        expected.scrollSpeed = 80
        XCTAssertEqual(saved, expected)
    }

    func testSettingsSurviveARoundTrip() throws {
        var settings = Settings()
        settings.lowerButton = .middleClick
        settings.tapTime = 0.2
        let decoded = try JSONDecoder().decode(Settings.self, from: JSONEncoder().encode(settings))
        XCTAssertEqual(decoded, settings)
    }
}
