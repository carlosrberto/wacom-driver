import AppKit
import CoreGraphics

/// Where the pointer's mouse and scroll events go; the system in the app, a
/// recorder in tests.
protocol PointerOutput: AnyObject {
    func mouse(_ type: CGEventType, at point: CGPoint, button: CGMouseButton, clickCount: Int64, delta: CGPoint)
    func scroll(dx: Int32, dy: Int32)
}

/// Posts events to the system, as if they came from a hardware mouse.
final class SystemPointerOutput: PointerOutput {
    private let source = CGEventSource(stateID: .hidSystemState)

    func mouse(_ type: CGEventType, at point: CGPoint, button: CGMouseButton, clickCount: Int64, delta: CGPoint) {
        guard let event = CGEvent(
            mouseEventSource: source, mouseType: type,
            mouseCursorPosition: point, mouseButton: button) else { return }
        event.setIntegerValueField(.mouseEventClickState, value: clickCount)
        event.setIntegerValueField(.mouseEventDeltaX, value: Int64(delta.x))
        event.setIntegerValueField(.mouseEventDeltaY, value: Int64(delta.y))
        event.post(tap: .cghidEventTap)
    }

    func scroll(dx: Int32, dy: Int32) {
        // Positive wheel values move the content down and to the right.
        CGEvent(
            scrollWheelEvent2Source: source, units: .pixel, wheelCount: 2,
            wheel1: dy, wheel2: dx, wheel3: 0)?
            .post(tap: .cghidEventTap)
    }
}

/// Turns pen reports into mouse and scroll events.
final class Pointer {
    private struct Button {
        let down: CGEventType, up: CGEventType, drag: CGEventType, id: CGMouseButton
    }
    // Index 0 is always the pen tip; 1 and 2 are whichever pen buttons are assigned to them.
    private let buttons = [
        Button(down: .leftMouseDown, up: .leftMouseUp, drag: .leftMouseDragged, id: .left),
        Button(down: .rightMouseDown, up: .rightMouseUp, drag: .rightMouseDragged, id: .right),
        Button(down: .otherMouseDown, up: .otherMouseUp, drag: .otherMouseDragged, id: .center),
    ]
    private let output: PointerOutput
    private let currentSettings: () -> Settings
    private let screenPoint: (Double, Double) -> CGPoint
    private let now: () -> TimeInterval
    private let doubleClickInterval: () -> TimeInterval
    private var pressed = [false, false, false]
    private var last = CGPoint.zero

    /// Pen position on the tablet, in millimetres, at the previous scroll report.
    private var scrollFrom: CGPoint?
    private var tipUsedForScroll = false
    private var scrollRemainder = CGPoint.zero

    private enum ScrollAxis { case horizontal, vertical }
    /// The axis this scroll is locked to; nil until the pen has moved far
    /// enough to show a direction, and whenever the lock is off.
    private var scrollAxis: ScrollAxis?
    /// Pen travel, in millimetres, collected while the direction is undecided.
    private var scrollPending = CGPoint.zero
    /// How far the pen must travel before its direction is trusted.
    private let axisLockDistance: CGFloat = 1

    private var pressPoint = CGPoint.zero
    /// Where the current press landed on the tablet, in millimetres.
    private var pressPen = CGPoint.zero
    private var holdingAtPress = false
    /// After a click, the cursor stays on it while a second tap would still
    /// make a double-click: the pen is close by and the time has not run out.
    private var holdingAfterClick = false
    private var clickCount: Int64 = 1
    private var lastPressTime = 0.0

    init(
        output: PointerOutput = SystemPointerOutput(),
        settings: @escaping () -> Settings = { SettingsStore.shared.settings },
        screenPoint: @escaping (Double, Double) -> CGPoint = { Screens.point(x: $0, y: $1) },
        now: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
        doubleClickInterval: @escaping () -> TimeInterval = { NSEvent.doubleClickInterval }
    ) {
        self.output = output
        self.currentSettings = settings
        self.screenPoint = screenPoint
        self.now = now
        self.doubleClickInterval = doubleClickInterval
    }

    func handle(_ report: PenReport) {
        guard report.inRange else {
            scrollFrom = nil
            return releaseAll()
        }

        let settings = currentSettings()
        func held(_ action: PenButtonAction) -> Bool {
            (report.upperButton && settings.upperButton == action)
                || (report.lowerButton && settings.lowerButton == action)
        }

        var p = screenPoint(report.x, report.y)
        // Physical pen position in millimetres; distances measured here do not
        // depend on the display layout.
        let pen = CGPoint(x: report.x / Tablet.unitsPerMM, y: report.y / Tablet.unitsPerMM)
        if held(.scroll) {
            // Hold the scroll button and drag the pen on the surface to pan: the
            // content follows the pen and the cursor stays where it was. Lifting
            // the tip pauses scrolling so the pen can be repositioned.
            releaseAll()
            guard report.tip else {
                scrollFrom = nil
                return
            }
            tipUsedForScroll = true
            if let from = scrollFrom {
                let travel = lockedToAxis(
                    CGPoint(x: pen.x - from.x, y: pen.y - from.y), enabled: settings.scrollAxisLock)
                scroll(dx: travel.x * settings.scrollSpeedHorizontal, dy: travel.y * settings.scrollSpeed)
            } else {
                // A new touch starts a new scroll, free to pick its direction.
                scrollRemainder = .zero
                scrollAxis = nil
                scrollPending = .zero
            }
            scrollFrom = pen
            return
        }
        scrollFrom = nil
        // If the button is released mid-scroll, don't turn the touching tip into a click.
        if !report.tip { tipUsedForScroll = false }
        let tip = report.tip && !tipUsedForScroll

        if pressed[0] && holdingAtPress {
            // A tap is over quickly, so a press is given more room to slide while
            // it could still be one; a longer press only gets the small tolerance.
            let couldBeTap = now() - lastPressTime < settings.tapTime
            var tolerance = couldBeTap ? max(settings.tapSlop, settings.clickSlop) : settings.clickSlop
            // The second tap of a double-click lands harder and slides further.
            // It already counts as landing on the first tap's spot, so it gets
            // the same room before it turns into a drag, however long it lasts.
            if clickCount > 1 { tolerance = max(tolerance, settings.doubleClickSlop) }
            if hypot(pen.x - pressPen.x, pen.y - pressPen.y) < tolerance {
                p = pressPoint
            } else {
                holdingAtPress = false
            }
        }

        if holdingAfterClick && !pressed[0] {
            // A hovering pen drifts. Following it between the two taps of a
            // double-click would move the cursor off the target and back.
            if couldContinueClick(at: pen, settings: settings) {
                p = pressPoint
            } else {
                holdingAfterClick = false
            }
        }

        let wanted = [tip, held(.rightClick), held(.middleClick)]
        var changed = false
        for i in buttons.indices where wanted[i] != pressed[i] {
            changed = true
            if i == 0 && wanted[i] {
                p = registerPress(at: p, pen: pen, settings: settings)
            }
            pressed[i] = wanted[i]
            // A press that ended without becoming a drag was a click.
            if i == 0 { holdingAfterClick = !wanted[i] && holdingAtPress }
            post(wanted[i] ? buttons[i].down : buttons[i].up, at: p, button: buttons[i])
        }

        if !changed && p != last {
            if let held = pressed.firstIndex(of: true) {
                post(buttons[held].drag, at: p, button: buttons[held])
            } else {
                post(.mouseMoved, at: p, button: buttons[0])
            }
        }
    }

    /// Releases anything still held, e.g. when the pen leaves range or the tablet is unplugged.
    func releaseAll() {
        for i in buttons.indices where pressed[i] {
            pressed[i] = false
            post(buttons[i].up, at: last, button: buttons[i])
        }
    }

    /// With the lock on, holds pen travel back until the pen has moved far
    /// enough to show a direction, then lets through only that axis, starting
    /// with what was held back. The lock lasts until the tip lifts.
    private func lockedToAxis(_ travel: CGPoint, enabled: Bool) -> CGPoint {
        guard enabled else { return travel }
        var travel = travel
        if scrollAxis == nil {
            scrollPending.x += travel.x
            scrollPending.y += travel.y
            guard hypot(scrollPending.x, scrollPending.y) >= axisLockDistance else { return .zero }
            scrollAxis = abs(scrollPending.x) > abs(scrollPending.y) ? .horizontal : .vertical
            travel = scrollPending
        }
        return scrollAxis == .horizontal ? CGPoint(x: travel.x, y: 0) : CGPoint(x: 0, y: travel.y)
    }

    private func scroll(dx: CGFloat, dy: CGFloat) {
        scrollRemainder.x += dx
        scrollRemainder.y += dy
        let wholeX = scrollRemainder.x.rounded(.towardZero)
        let wholeY = scrollRemainder.y.rounded(.towardZero)
        guard wholeX != 0 || wholeY != 0 else { return }
        scrollRemainder.x -= wholeX
        scrollRemainder.y -= wholeY
        output.scroll(dx: Int32(wholeX), dy: Int32(wholeY))
    }

    /// Whether a tap at `pen` right now would be the next click of a
    /// double-click on the last press, rather than a click of its own.
    ///
    /// A real double-tap is quick. Within the double-tap time of the first
    /// press, a tap anywhere inside the double-click distance continues the
    /// click; after it, only a tap back on the same spot does. That keeps a
    /// quick click on a neighbouring target, such as the next row of a table,
    /// its own click.
    private func couldContinueClick(at pen: CGPoint, settings: Settings) -> Bool {
        let elapsed = now() - lastPressTime
        let distance = hypot(pen.x - pressPen.x, pen.y - pressPen.y)
        if elapsed < min(settings.doubleTapTime, doubleClickInterval()) {
            return distance < settings.doubleClickSlop
        }
        // Slower than a double-tap: it has to come back to the same spot.
        return elapsed < doubleClickInterval() && distance < min(settings.clickSlop, settings.doubleClickSlop)
    }

    private func registerPress(at p: CGPoint, pen: CGPoint, settings: Settings) -> CGPoint {
        let isRepeat = couldContinueClick(at: pen, settings: settings)
        pressPen = pen
        clickCount = isRepeat ? clickCount + 1 : 1
        lastPressTime = now()
        // Land repeat clicks on the first click's spot so double-clicks register.
        if !isRepeat { pressPoint = p }
        holdingAtPress = true
        return pressPoint
    }

    private func post(_ type: CGEventType, at p: CGPoint, button: Button) {
        output.mouse(
            type, at: p, button: button.id,
            clickCount: button.id == .left ? clickCount : 1,
            delta: CGPoint(x: p.x - last.x, y: p.y - last.y))
        last = p
    }
}
