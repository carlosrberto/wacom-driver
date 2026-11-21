import CoreGraphics
import XCTest

final class TabletButtonsTests: XCTestCase {
    private var recorder: Recorder!
    private var settings: Settings!
    private var appActions: [TabletButtonAction] = []
    private var buttons: TabletButtons!

    private let undo = KeyCombo(keyCode: 6, command: true, label: "Z")

    override func setUp() {
        recorder = Recorder()
        settings = Settings()
        appActions = []
        buttons = TabletButtons(
            output: recorder,
            settings: { [unowned self] in self.settings },
            onAppAction: { [unowned self] in self.appActions.append($0) })
    }

    private func bind(_ index: Int, _ action: TabletButtonAction, shortcut: KeyCombo? = nil) {
        settings.tabletButtons[index] = TabletButtonBinding(action: action, shortcut: shortcut)
    }

    func testUnassignedButtonsDoNothing() {
        buttons.handle(0b1111)
        buttons.handle(0)
        XCTAssertEqual(recorder.events, [])
        XCTAssertEqual(appActions, [])
    }

    func testShortcutKeyGoesDownAndUpWithTheButton() {
        bind(0, .shortcut, shortcut: undo)
        buttons.handle(0b0001)
        buttons.handle(0b0001)   // still held: nothing new
        XCTAssertEqual(recorder.events, [.key(undo, down: true)])
        buttons.handle(0)
        XCTAssertEqual(recorder.events, [.key(undo, down: true), .key(undo, down: false)])
    }

    func testShortcutActionWithNothingRecordedDoesNothing() {
        bind(0, .shortcut)
        buttons.handle(0b0001)
        buttons.handle(0)
        XCTAssertEqual(recorder.events, [])
    }

    func testModifierIsHeldWhileTheButtonIsDown() {
        bind(1, .holdShift)
        buttons.handle(0b0010)
        buttons.handle(0)
        XCTAssertEqual(recorder.events, [
            .modifiers(CGEventFlags.maskShift.rawValue),
            .modifiers(0),
        ])
    }

    func testTwoModifierButtonsCombine() {
        bind(0, .holdCommand)
        bind(1, .holdOption)
        buttons.handle(0b0001)
        buttons.handle(0b0011)
        buttons.handle(0b0010)
        XCTAssertEqual(recorder.events, [
            .modifiers(CGEventFlags.maskCommand.rawValue),
            .modifiers(CGEventFlags([.maskCommand, .maskAlternate]).rawValue),
            .modifiers(CGEventFlags.maskAlternate.rawValue),
        ])
    }

    func testMouseActionsClickOnPress() {
        bind(0, .middleClick)
        bind(1, .rightClick)
        bind(2, .doubleClick)
        buttons.handle(0b0001)
        buttons.handle(0b0010)
        buttons.handle(0b0100)
        buttons.handle(0)
        XCTAssertEqual(recorder.events, [
            .click(.center, count: 1), .click(.right, count: 1), .click(.left, count: 2),
        ])
    }

    func testAppActionsAreHandedToTheApp() {
        bind(2, .openSettings)
        bind(3, .nextDisplay)
        buttons.handle(0b0100)
        buttons.handle(0b1100)
        XCTAssertEqual(appActions, [.openSettings, .nextDisplay])
        XCTAssertEqual(recorder.events, [])
    }

    func testReleaseUndoesTheActionTheButtonWasPressedWith() {
        bind(0, .shortcut, shortcut: undo)
        buttons.handle(0b0001)
        bind(0, .holdShift)      // changed in the settings while held
        buttons.handle(0)
        XCTAssertEqual(recorder.events, [.key(undo, down: true), .key(undo, down: false)])
    }

    func testReleaseAllLetsGoOfEverything() {
        bind(0, .shortcut, shortcut: undo)
        bind(1, .holdControl)
        buttons.handle(0b0011)
        buttons.releaseAll()
        XCTAssertEqual(Array(recorder.events.suffix(2)), [.key(undo, down: false), .modifiers(0)])
    }
}
