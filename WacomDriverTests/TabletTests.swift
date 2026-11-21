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

final class PadReportTests: XCTestCase {
    private func parse(_ bytes: [UInt8]) -> PadReport? {
        bytes.withUnsafeBufferPointer { PadReport($0) }
    }

    func testReadsOneBitPerButton() throws {
        XCTAssertEqual(try XCTUnwrap(parse([0x11, 0b0101, 0, 0])).buttons, 0b0101)
        XCTAssertEqual(try XCTUnwrap(parse([0x11, 0x00])).buttons, 0)
    }

    func testIgnoresTheBitsThatAreNotButtons() throws {
        XCTAssertEqual(try XCTUnwrap(parse([0x11, 0xF8])).buttons, 0b1000)
    }

    func testIgnoresOtherReportsAndShortOnes() {
        XCTAssertNil(parse([0x10, 0x01]))
        XCTAssertNil(parse([0x11]))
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

final class LoginItemTests: XCTestCase {
    private var folder: URL!

    override func setUp() {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
    }

    private func item(executable: String = "/Applications/Wacom Driver.app/Contents/MacOS/WacomDriver") -> LoginItem {
        LoginItem(
            executable: executable,
            agentURL: folder.appendingPathComponent("LaunchAgents/agent.plist"),
            logPath: folder.appendingPathComponent("Logs/driver.log").path)
    }

    func testEnablingWritesAnAgentThatStartsThisCopyAndRestartsItAfterACrash() throws {
        let item = item()
        XCTAssertFalse(item.isEnabled)
        try item.enable()
        XCTAssertTrue(item.isEnabled)

        let data = try Data(contentsOf: item.agentURL)
        let plist = try XCTUnwrap(
            PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        XCTAssertEqual(plist["Label"] as? String, "com.carlosroberto.wacom-driver")
        XCTAssertEqual(plist["ProgramArguments"] as? [String], [item.executable])
        XCTAssertEqual(plist["RunAtLoad"] as? Bool, true)
        XCTAssertEqual(plist["KeepAlive"] as? [String: Bool], ["SuccessfulExit": false])
    }

    func testDisablingRemovesTheAgent() throws {
        let item = item()
        try item.enable()
        try item.disable()
        XCTAssertFalse(item.isEnabled)
        XCTAssertNil(item.registeredExecutable)
        try item.disable()   // already off: not an error
    }

    func testAnAgentForAnotherCopyDoesNotCountAsEnabled() throws {
        try item(executable: "/Applications/Old.app/Contents/MacOS/WacomDriver").enable()
        XCTAssertFalse(item().isEnabled)
        XCTAssertEqual(item().registeredExecutable, "/Applications/Old.app/Contents/MacOS/WacomDriver")
    }

    func testABuildFolderCopyCannotRegisterItself() {
        let build = item(executable:
            "/Users/someone/Library/Developer/Xcode/DerivedData/WacomDriver-abc/Build/Products/Debug/WacomDriver.app/Contents/MacOS/WacomDriver")
        XCTAssertFalse(build.canEnable)
        XCTAssertThrowsError(try build.enable())
        XCTAssertFalse(FileManager.default.fileExists(atPath: build.agentURL.path))
    }
}

final class SettingsTests: XCTestCase {
    func testMissingKeysKeepTheirDefaults() throws {
        let saved = try JSONDecoder().decode(Settings.self, from: Data(#"{"scrollSpeed": 80}"#.utf8))
        var expected = Settings()
        expected.scrollSpeed = 80
        XCTAssertEqual(saved, expected)
    }

    func testThereIsAlwaysOneBindingPerTabletButton() throws {
        let json = #"{"tabletButtons": [{"action": "holdShift"}]}"#
        let saved = try JSONDecoder().decode(Settings.self, from: Data(json.utf8))
        XCTAssertEqual(saved.tabletButtons.count, Tablet.buttonCount)
        XCTAssertEqual(saved.tabletButtons[0].action, .holdShift)
        XCTAssertEqual(saved.tabletButtons[3], TabletButtonBinding())
    }

    func testSettingsSurviveARoundTrip() throws {
        var settings = Settings()
        settings.lowerButton = .middleClick
        settings.mappedDisplay = "A-DISPLAY"
        settings.tabletButtons[1] = TabletButtonBinding(
            action: .shortcut, shortcut: KeyCombo(keyCode: 6, command: true, label: "Z"))
        settings.tapTime = 0.2
        let decoded = try JSONDecoder().decode(Settings.self, from: JSONEncoder().encode(settings))
        XCTAssertEqual(decoded, settings)
    }
}
