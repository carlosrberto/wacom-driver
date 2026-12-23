import CoreGraphics
import XCTest

/// Builds a pen report the way the tablet sends it, from a position in millimetres.
func penReport(
    _ xMM: Double, _ yMM: Double,
    tip: Bool = false, lower: Bool = false, upper: Bool = false, inRange: Bool = true
) -> PenReport {
    let x = Int((xMM * Tablet.unitsPerMM).rounded())
    let y = Int((yMM * Tablet.unitsPerMM).rounded())
    var flags: UInt8 = 0
    if tip { flags |= 0x01 }
    if lower { flags |= 0x02 }
    if upper { flags |= 0x04 }
    if inRange { flags |= 0x20 }
    let bytes: [UInt8] = [
        Tablet.penReportID, flags,
        UInt8(x & 0xFF), UInt8((x >> 8) & 0xFF), UInt8((x >> 16) & 0xFF),
        UInt8(y & 0xFF), UInt8((y >> 8) & 0xFF), UInt8((y >> 16) & 0xFF),
        0, 0,
    ]
    return bytes.withUnsafeBufferPointer { PenReport($0)! }
}

enum Recorded: Equatable {
    case mouse(CGEventType, CGPoint, CGMouseButton, clicks: Int64)
    case scroll(dx: Int32, dy: Int32)
    case key(KeyCombo, down: Bool)
    case modifiers(UInt64)
    case click(CGMouseButton, count: Int)
}

final class Recorder: PointerOutput {
    var events: [Recorded] = []

    func mouse(_ type: CGEventType, at point: CGPoint, button: CGMouseButton, clickCount: Int64, delta: CGPoint) {
        events.append(.mouse(type, point, button, clicks: clickCount))
    }

    func scroll(dx: Int32, dy: Int32) {
        events.append(.scroll(dx: dx, dy: dy))
    }

    func key(_ combo: KeyCombo, down: Bool) {
        events.append(.key(combo, down: down))
    }

    func setHeldModifiers(_ flags: CGEventFlags) {
        events.append(.modifiers(flags.rawValue))
    }

    func click(_ button: CGMouseButton, count: Int) {
        events.append(.click(button, count: count))
    }

    var mouseTypes: [CGEventType] {
        events.compactMap { if case let .mouse(type, _, _, _) = $0 { return type } else { return nil } }
    }
}

final class PointerTests: XCTestCase {
    private var recorder: Recorder!
    private var settings: Settings!
    private var clock = 0.0
    private var pointer: Pointer!

    override func setUp() {
        recorder = Recorder()
        settings = Settings()
        clock = 100
        // One millimetre on the tablet is 10 points on screen.
        pointer = Pointer(
            output: recorder,
            settings: { [unowned self] in self.settings },
            screenPoint: { x, y in CGPoint(x: x / 10, y: y / 10) },
            now: { [unowned self] in self.clock },
            doubleClickInterval: { 0.5 })
    }

    private func pen(
        _ x: Double, _ y: Double,
        tip: Bool = false, lower: Bool = false, upper: Bool = false, inRange: Bool = true
    ) {
        pointer.handle(penReport(x, y, tip: tip, lower: lower, upper: upper, inRange: inRange))
    }

    private func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * 10, y: y * 10) }

    // MARK: Moving

    func testHoveringMovesTheCursor() {
        pen(10, 10)
        pen(20, 15)
        XCTAssertEqual(recorder.events, [
            .mouse(.mouseMoved, at(10, 10), .left, clicks: 1),
            .mouse(.mouseMoved, at(20, 15), .left, clicks: 1),
        ])
    }

    func testAStillPenPostsNothingNew() {
        pen(10, 10)
        pen(10, 10)
        XCTAssertEqual(recorder.events.count, 1)
    }

    // MARK: Clicking and dragging

    func testQuickTapThatSlidesIsACleanClick() {
        pen(10, 10)
        pen(10, 10, tip: true)
        clock += 0.05
        pen(11, 10, tip: true)   // 1 mm: inside the quick-tap tolerance
        pen(11, 10)
        XCTAssertEqual(recorder.events, [
            .mouse(.mouseMoved, at(10, 10), .left, clicks: 1),
            .mouse(.leftMouseDown, at(10, 10), .left, clicks: 1),
            .mouse(.leftMouseUp, at(10, 10), .left, clicks: 1),
        ])
    }

    func testFastLongStrokeDragsImmediately() {
        pen(10, 10, tip: true)
        clock += 0.01
        pen(12, 10, tip: true)   // 2 mm: beyond the quick-tap tolerance
        XCTAssertEqual(recorder.events.last, .mouse(.leftMouseDragged, at(12, 10), .left, clicks: 1))
    }

    func testHeldPressDragsOnSmallMovement() {
        pen(10, 10, tip: true)
        clock += 0.3             // past the quick-tap time
        pen(11, 10, tip: true)   // 1 mm: beyond the drag threshold
        XCTAssertEqual(recorder.events.last, .mouse(.leftMouseDragged, at(11, 10), .left, clicks: 1))
    }

    func testHeldPressIgnoresJitterBelowTheDragThreshold() {
        pen(10, 10, tip: true)
        clock += 0.3
        pen(10.5, 10, tip: true)
        XCTAssertFalse(recorder.mouseTypes.contains(.leftMouseDragged))
    }

    func testOnceDraggingTheCursorFollowsThePenExactly() {
        pen(10, 10, tip: true)
        clock += 0.3
        pen(12, 10, tip: true)
        pen(12.1, 10, tip: true)
        XCTAssertEqual(recorder.events.last, .mouse(.leftMouseDragged, at(12.1, 10), .left, clicks: 1))
    }

    func testDoubleClickLandsOnTheFirstClick() {
        pen(10, 10, tip: true)
        pen(10, 10)
        clock += 0.2
        pen(11, 10.5, tip: true)
        pen(11, 10.5)
        XCTAssertEqual(Array(recorder.events.suffix(2)), [
            .mouse(.leftMouseDown, at(10, 10), .left, clicks: 2),
            .mouse(.leftMouseUp, at(10, 10), .left, clicks: 2),
        ])
    }

    func testSecondClickOfADoubleClickDoesNotDragWhenItSlides() {
        pen(10, 10, tip: true)
        pen(10, 10)
        clock += 0.2
        pen(10.5, 10, tip: true)
        clock += 0.3             // held past the quick-tap time
        pen(12, 10, tip: true)   // slid 1.5 mm: a drag on a first click, not on a second
        pen(12, 10)
        XCTAssertFalse(recorder.mouseTypes.contains(.leftMouseDragged))
        XCTAssertEqual(recorder.events.last, .mouse(.leftMouseUp, at(10, 10), .left, clicks: 2))
    }

    func testSecondClickOfADoubleClickStillDragsOnALongStroke() {
        pen(10, 10, tip: true)
        pen(10, 10)
        clock += 0.2
        pen(10, 10, tip: true)
        pen(13, 10, tip: true)   // 3 mm: beyond the double-click distance
        XCTAssertEqual(recorder.events.last, .mouse(.leftMouseDragged, at(13, 10), .left, clicks: 2))
    }

    func testCursorStaysPutBetweenTheTapsOfADoubleClick() {
        pen(10, 10, tip: true)
        pen(10, 10)
        clock += 0.1
        pen(10.5, 10.5)          // hovering, a little off
        pen(11, 10)
        XCTAssertEqual(recorder.events.count, 2, "only the click itself: no cursor movement")
    }

    func testCursorFollowsThePenAgainOnceTheDoubleClickTimeIsOver() {
        pen(10, 10, tip: true)
        pen(10, 10)
        pen(10.5, 10.5)
        clock += 0.6
        pen(10.5, 10.5)
        XCTAssertEqual(recorder.events.last, .mouse(.mouseMoved, at(10.5, 10.5), .left, clicks: 1))
    }

    func testCursorFollowsThePenAtOnceWhenItLeavesTheClick() {
        pen(10, 10, tip: true)
        pen(10, 10)
        pen(14, 10)              // 4 mm away: not a double-click any more
        XCTAssertEqual(recorder.events.last, .mouse(.mouseMoved, at(14, 10), .left, clicks: 1))
    }

    func testCursorIsNotHeldAfterADrag() {
        pen(10, 10, tip: true)
        pen(15, 10, tip: true)
        pen(15, 10)
        pen(15.5, 10)
        XCTAssertEqual(recorder.events.last, .mouse(.mouseMoved, at(15.5, 10), .left, clicks: 1))
    }

    func testAClickOnANeighbouringTargetIsItsOwnClick() {
        pen(10, 10, tip: true)
        pen(10, 10)
        clock += 0.4             // slower than a double-tap
        pen(10, 11.5)            // the next row: the cursor follows at once
        XCTAssertEqual(recorder.events.last, .mouse(.mouseMoved, at(10, 11.5), .left, clicks: 1))
        pen(10, 11.5, tip: true)
        XCTAssertEqual(recorder.events.last, .mouse(.leftMouseDown, at(10, 11.5), .left, clicks: 1))
    }

    func testAnUnhurriedDoubleClickOnTheSameSpotStillCounts() {
        pen(10, 10, tip: true)
        pen(10, 10)
        clock += 0.4
        pen(10.5, 10, tip: true) // back on the same spot, within the drag threshold
        XCTAssertEqual(recorder.events.last, .mouse(.leftMouseDown, at(10, 10), .left, clicks: 2))
    }

    func testDoubleTapTimeFollowsTheSettings() {
        settings.doubleTapTime = 0.15
        pen(10, 10, tip: true)
        pen(10, 10)
        clock += 0.2             // a double-tap by default, too slow for 0.15 s
        pen(10, 11.5, tip: true)
        XCTAssertEqual(recorder.events.last, .mouse(.leftMouseDown, at(10, 11.5), .left, clicks: 1))
    }

    func testSlowSecondClickIsASingleClick() {
        pen(10, 10, tip: true)
        pen(10, 10)
        clock += 1
        pen(10, 10, tip: true)
        XCTAssertEqual(recorder.events.last, .mouse(.leftMouseDown, at(10, 10), .left, clicks: 1))
    }

    func testDistantSecondClickIsASingleClick() {
        pen(10, 10, tip: true)
        pen(10, 10)
        clock += 0.2
        pen(20, 10)
        pen(20, 10, tip: true)
        XCTAssertEqual(recorder.events.last, .mouse(.leftMouseDown, at(20, 10), .left, clicks: 1))
    }

    func testLeavingRangeReleasesAHeldButton() {
        pen(10, 10, tip: true)
        pen(10, 10, tip: true, inRange: false)
        XCTAssertEqual(recorder.events.last, .mouse(.leftMouseUp, at(10, 10), .left, clicks: 1))
    }

    // MARK: Pen buttons

    func testUpperButtonRightClicksByDefault() {
        pen(10, 10)
        pen(10, 10, upper: true)
        pen(10, 10)
        XCTAssertEqual(Array(recorder.events.suffix(2)), [
            .mouse(.rightMouseDown, at(10, 10), .right, clicks: 1),
            .mouse(.rightMouseUp, at(10, 10), .right, clicks: 1),
        ])
    }

    func testButtonsFollowTheSettings() {
        settings.lowerButton = .middleClick
        settings.upperButton = .none
        pen(10, 10)
        pen(10, 10, lower: true)
        pen(10, 10, lower: true, upper: true)
        XCTAssertEqual(recorder.events.last, .mouse(.otherMouseDown, at(10, 10), .center, clicks: 1))
        XCTAssertFalse(recorder.mouseTypes.contains(.rightMouseDown))
    }

    // MARK: Orientation and smoothing

    func testLeftHandedTurnsTheTabletHalfATurn() {
        settings.leftHanded = true
        pen(10, 10)
        XCTAssertEqual(recorder.events, [.mouse(.mouseMoved, at(142, 85), .left, clicks: 1)])
    }

    func testLeftHandedScrollStillFollowsThePen() {
        settings.leftHanded = true
        pen(10, 10, tip: true, lower: true)
        pen(10, 12, tip: true, lower: true)   // towards the user's top edge once turned
        XCTAssertEqual(recorder.events, [.scroll(dx: 0, dy: -90)])
    }

    func testSmoothingMovesPartOfTheWayEachReport() {
        settings.smoothing = 0.5
        pen(10, 10)
        pen(20, 10)
        pen(20, 10)
        XCTAssertEqual(recorder.events, [
            .mouse(.mouseMoved, at(10, 10), .left, clicks: 1),
            .mouse(.mouseMoved, at(15, 10), .left, clicks: 1),
            .mouse(.mouseMoved, at(17.5, 10), .left, clicks: 1),
        ])
    }

    func testSmoothingStartsAfreshWhenThePenComesBackIntoRange() {
        settings.smoothing = 0.5
        pen(10, 10)
        pen(10, 10, inRange: false)
        pen(60, 40)
        XCTAssertEqual(recorder.events.last, .mouse(.mouseMoved, at(60, 40), .left, clicks: 1))
    }

    // MARK: Scrolling

    func testReversedScrollMovesAgainstThePen() {
        settings.scrollInverted = true
        pen(10, 10, tip: true, lower: true)
        pen(10, 12, tip: true, lower: true)
        XCTAssertEqual(recorder.events, [.scroll(dx: 0, dy: -90)])
    }

    func testAxisLockDistanceFollowsTheSettings() {
        settings.scrollAxisLockDistance = 3
        pen(10, 10, tip: true, lower: true)
        pen(10, 12, tip: true, lower: true)   // 2 mm: not enough to pick a direction yet
        XCTAssertEqual(recorder.events, [])
        pen(10, 14, tip: true, lower: true)
        XCTAssertEqual(recorder.events, [.scroll(dx: 0, dy: 180)])
    }

    func testScrollButtonWithTipDownScrollsWithoutMovingOrClicking() {
        pen(10, 10, lower: true)
        pen(10, 10, tip: true, lower: true)
        pen(10, 12, tip: true, lower: true)
        XCTAssertEqual(recorder.events, [.scroll(dx: 0, dy: 90)])
    }

    func testWithoutTheAxisLockScrollingIsFree() {
        settings.scrollAxisLock = false
        pen(10, 10, tip: true, lower: true)
        pen(11, 12, tip: true, lower: true)
        XCTAssertEqual(recorder.events, [.scroll(dx: 100, dy: 90)])
    }

    func testScrollLocksToTheDirectionItStartsIn() {
        pen(10, 10, tip: true, lower: true)
        pen(10.5, 12, tip: true, lower: true)    // mostly down
        pen(13, 12.5, tip: true, lower: true)    // then mostly sideways: still vertical
        XCTAssertEqual(recorder.events, [.scroll(dx: 0, dy: 90), .scroll(dx: 0, dy: 22)])
    }

    func testScrollCanLockSideways() {
        pen(10, 10, tip: true, lower: true)
        pen(12, 10.5, tip: true, lower: true)
        XCTAssertEqual(recorder.events, [.scroll(dx: 200, dy: 0)])
    }

    func testAxisLockWaitsForAClearDirectionThenCatchesUp() {
        pen(10, 10, tip: true, lower: true)
        pen(10, 10.5, tip: true, lower: true)    // too little to tell
        XCTAssertEqual(recorder.events, [])
        pen(10, 12, tip: true, lower: true)
        XCTAssertEqual(recorder.events, [.scroll(dx: 0, dy: 90)])
    }

    func testLiftingTheTipReleasesTheAxisLock() {
        pen(10, 10, tip: true, lower: true)
        pen(10, 12, tip: true, lower: true)      // locked vertical
        pen(10, 12, lower: true)                 // lift
        pen(10, 12, tip: true, lower: true)
        pen(12, 12, tip: true, lower: true)      // a new scroll, sideways
        XCTAssertEqual(recorder.events, [.scroll(dx: 0, dy: 90), .scroll(dx: 200, dy: 0)])
    }

    func testScrollSpeedFollowsTheSettings() {
        settings.scrollSpeed = 10
        pen(10, 10, tip: true, lower: true)
        pen(10, 13, tip: true, lower: true)
        XCTAssertEqual(recorder.events, [.scroll(dx: 0, dy: 30)])
    }

    func testHorizontalSpeedIsSeparateFromVertical() {
        settings.scrollSpeed = 10
        settings.scrollSpeedHorizontal = 30
        pen(10, 10, tip: true, lower: true)
        pen(13, 10, tip: true, lower: true)
        XCTAssertEqual(recorder.events, [.scroll(dx: 90, dy: 0)])
    }

    func testHoveringWithTheScrollButtonDoesNothing() {
        pen(10, 10, lower: true)
        pen(30, 30, lower: true)
        XCTAssertEqual(recorder.events, [])
    }

    func testLiftingTheTipPausesScrolling() {
        pen(10, 10, tip: true, lower: true)
        pen(10, 12, tip: true, lower: true)
        pen(10, 12, lower: true)             // lift
        pen(10, 30, lower: true)             // reposition in the air
        pen(10, 30, tip: true, lower: true)  // touch again: a new starting point
        pen(10, 31, tip: true, lower: true)
        XCTAssertEqual(recorder.events, [.scroll(dx: 0, dy: 90), .scroll(dx: 0, dy: 45)])
    }

    func testReleasingTheScrollButtonWithTheTipDownDoesNotClick() {
        pen(10, 10, tip: true, lower: true)
        pen(10, 12, tip: true, lower: true)
        pen(10, 12, tip: true)
        pen(10, 14, tip: true)
        XCTAssertFalse(recorder.mouseTypes.contains(.leftMouseDown))

        pen(10, 14)              // lift, then a real tap works again
        pen(10, 14, tip: true)
        XCTAssertEqual(recorder.events.last, .mouse(.leftMouseDown, at(10, 14), .left, clicks: 1))
    }

    func testPressingTheScrollButtonMidDragReleasesTheDrag() {
        pen(10, 10, tip: true)
        pen(10, 10, tip: true, lower: true)
        XCTAssertEqual(recorder.events.last, .mouse(.leftMouseUp, at(10, 10), .left, clicks: 1))
    }
}

/// The modifier keys put on posted events. They come from the keyboard's own
/// events, never from the system's modifier state, which posted events write.
final class ModifierFlagsTests: XCTestCase {
    private let nonCoalesced = CGEventFlags(rawValue: 0x100)

    func testAnEventKeepsOnlyTheModifiersGiven() {
        let stale: CGEventFlags = [.maskCommand, nonCoalesced]
        XCTAssertEqual(SystemPointerOutput.flags(stale, withModifiers: []), nonCoalesced)
        XCTAssertEqual(
            SystemPointerOutput.flags(stale, withModifiers: [.maskShift]), [.maskShift, nonCoalesced])
    }

    func testOnlyRealKeyPressesAreFollowed() throws {
        let event = try XCTUnwrap(CGEvent(keyboardEventSource: nil, virtualKey: 55, keyDown: true))
        event.flags = [.maskCommand, nonCoalesced]
        event.setIntegerValueField(.eventSourceUnixProcessID, value: 0)
        XCTAssertEqual(SystemPointerOutput.keyboardModifiers(of: event), [.maskCommand])
        event.setIntegerValueField(.eventSourceUnixProcessID, value: 1234)
        XCTAssertNil(SystemPointerOutput.keyboardModifiers(of: event))
    }
}
