import AppKit
import CoreGraphics

/// Where the pointer's mouse and scroll events go; the system in the app, a
/// recorder in tests.
protocol PointerOutput: AnyObject {
    func mouse(_ type: CGEventType, at point: CGPoint, button: CGMouseButton, clickCount: Int64, delta: CGPoint)
    func scroll(dx: Int32, dy: Int32)
    /// A key going down or up, with the modifiers of its shortcut.
    func key(_ combo: KeyCombo, down: Bool)
    /// Modifier keys to hold from now on, also across mouse events.
    func setHeldModifiers(_ flags: CGEventFlags)
    /// A click where the cursor is now.
    func click(_ button: CGMouseButton, count: Int)
}

/// Posts events to the system, as if they came from hardware.
final class SystemPointerOutput: PointerOutput {
    private let source = CGEventSource(stateID: .hidSystemState)
    private var heldModifiers: CGEventFlags = []
    /// The modifier keys down on the keyboard, followed from the keyboard's
    /// own events. Never read from the system's modifier state: an event
    /// posted here writes its flags into that state, so one event carrying a
    /// key that was just released would keep the key down for good.
    private var keyboardModifiers: CGEventFlags = []
    private var keyboardTap: CFMachPort?

    static let modifierKeys: CGEventFlags = [
        .maskCommand, .maskShift, .maskAlternate, .maskControl, .maskSecondaryFn, .maskAlphaShift,
    ]

    /// An event's flags with its modifier keys replaced by the ones given.
    static func flags(_ flags: CGEventFlags, withModifiers modifiers: CGEventFlags) -> CGEventFlags {
        flags.subtracting(modifierKeys).union(modifiers.intersection(modifierKeys))
    }

    /// The modifier keys of a keyboard event to follow, or nil for an event
    /// that some program posted: only real key presses count.
    static func keyboardModifiers(of event: CGEvent) -> CGEventFlags? {
        guard event.getIntegerValueField(.eventSourceUnixProcessID) == 0 else { return nil }
        return event.flags.intersection(modifierKeys)
    }

    /// Starts following the keyboard's modifier keys, so that a click with
    /// Command or Shift held is a Command-click or a Shift-click. A
    /// listen-only event tap, since an `NSEvent` monitor is not told of
    /// every release. Returns false when macOS refuses the tap.
    @discardableResult
    func followKeyboard() -> Bool {
        guard keyboardTap == nil else { return true }
        let mask = CGEventMask(1) << CGEventMask(CGEventType.flagsChanged.rawValue)
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .tailAppendEventTap, options: .listenOnly,
            eventsOfInterest: mask,
            callback: { _, type, event, context in
                if let context {
                    Unmanaged<SystemPointerOutput>.fromOpaque(context).takeUnretainedValue()
                        .keyboardTapEvent(type, event)
                }
                return Unmanaged.passUnretained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return false }
        keyboardTap = tap
        // The common modes, like the tablet: a release while a menu is open counts too.
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
        return true
    }

    private func keyboardTapEvent(_ type: CGEventType, _ event: CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            // A release may have been missed meanwhile: better no key than a stuck one.
            keyboardModifiers = []
            if let keyboardTap { CGEvent.tapEnable(tap: keyboardTap, enable: true) }
        } else if type == .flagsChanged, let modifiers = Self.keyboardModifiers(of: event) {
            keyboardModifiers = modifiers
        }
    }

    func mouse(_ type: CGEventType, at point: CGPoint, button: CGMouseButton, clickCount: Int64, delta: CGPoint) {
        guard let event = CGEvent(
            mouseEventSource: source, mouseType: type,
            mouseCursorPosition: point, mouseButton: button) else { return }
        event.setIntegerValueField(.mouseEventClickState, value: clickCount)
        event.setIntegerValueField(.mouseEventDeltaX, value: Int64(delta.x))
        event.setIntegerValueField(.mouseEventDeltaY, value: Int64(delta.y))
        // Refused at start when the permission came later: ask again at a click.
        if keyboardTap == nil, type == .leftMouseDown { followKeyboard() }
        event.flags = Self.flags(event.flags, withModifiers: keyboardModifiers.union(heldModifiers))
        event.post(tap: .cghidEventTap)
    }

    func scroll(dx: Int32, dy: Int32) {
        // Positive wheel values move the content down and to the right.
        guard let event = CGEvent(
            scrollWheelEvent2Source: source, units: .pixel, wheelCount: 2,
            wheel1: dy, wheel2: dx, wheel3: 0) else { return }
        event.flags = Self.flags(event.flags, withModifiers: keyboardModifiers.union(heldModifiers))
        event.post(tap: .cghidEventTap)
    }

    func key(_ combo: KeyCombo, down: Bool) {
        guard let event = CGEvent(keyboardEventSource: source, virtualKey: combo.keyCode, keyDown: down) else { return }
        var flags = heldModifiers
        if combo.command { flags.insert(.maskCommand) }
        if combo.shift { flags.insert(.maskShift) }
        if combo.option { flags.insert(.maskAlternate) }
        if combo.control { flags.insert(.maskControl) }
        event.flags = flags
        event.post(tap: .cghidEventTap)
    }

    func setHeldModifiers(_ flags: CGEventFlags) {
        // The left-hand modifier keys, pressed or released like real ones, so
        // apps that watch the keyboard see them too.
        let keys: [(CGEventFlags, CGKeyCode)] = [
            (.maskShift, 56), (.maskControl, 59), (.maskAlternate, 58), (.maskCommand, 55),
        ]
        for (flag, keyCode) in keys where flags.contains(flag) != heldModifiers.contains(flag) {
            guard let event = CGEvent(
                keyboardEventSource: source, virtualKey: keyCode, keyDown: flags.contains(flag)) else { continue }
            event.type = .flagsChanged
            event.flags = flags
            event.post(tap: .cghidEventTap)
        }
        heldModifiers = flags
    }

    func click(_ button: CGMouseButton, count: Int) {
        guard let point = CGEvent(source: nil)?.location else { return }
        let types: (CGEventType, CGEventType)
        switch button {
        case .left: types = (.leftMouseDown, .leftMouseUp)
        case .right: types = (.rightMouseDown, .rightMouseUp)
        default: types = (.otherMouseDown, .otherMouseUp)
        }
        for number in 1...max(count, 1) {
            mouse(types.0, at: point, button: button, clickCount: Int64(number), delta: .zero)
            mouse(types.1, at: point, button: button, clickCount: Int64(number), delta: .zero)
        }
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
    /// The previous position after smoothing, in tablet units; nil when the
    /// pen has just come into range.
    private var smoothed: CGPoint?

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
        screenPoint: @escaping (Double, Double) -> CGPoint = {
            Screens.point(x: $0, y: $1, display: SettingsStore.shared.settings.mappedDisplay)
        },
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
            smoothed = nil
            return releaseAll()
        }

        let settings = currentSettings()
        func held(_ action: PenButtonAction) -> Bool {
            (report.upperButton && settings.upperButton == action)
                || (report.lowerButton && settings.lowerButton == action)
        }

        let position = tabletPosition(of: report, settings: settings)
        var p = screenPoint(position.x, position.y)
        // Physical pen position in millimetres; distances measured here do not
        // depend on the display layout.
        let pen = CGPoint(x: position.x / Tablet.unitsPerMM, y: position.y / Tablet.unitsPerMM)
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
                let travel = lockedToAxis(CGPoint(x: pen.x - from.x, y: pen.y - from.y), settings: settings)
                let direction: CGFloat = settings.scrollInverted ? -1 : 1
                scroll(
                    dx: travel.x * settings.scrollSpeedHorizontal * direction,
                    dy: travel.y * settings.scrollSpeed * direction)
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

    /// Where the pen is on the tablet, in tablet units, after the orientation
    /// and smoothing settings.
    private func tabletPosition(of report: PenReport, settings: Settings) -> CGPoint {
        var position = CGPoint(x: report.x, y: report.y)
        if settings.leftHanded {
            // The tablet is turned half a turn, so both axes run the other way.
            position = CGPoint(x: Tablet.maxX - position.x, y: Tablet.maxY - position.y)
        }
        if settings.smoothing > 0, let previous = smoothed {
            // Move only part of the way to the new position each report, which
            // averages out jitter and makes the cursor trail the pen a little.
            let weight = 1 - min(settings.smoothing, 0.95)
            position = CGPoint(
                x: previous.x + (position.x - previous.x) * weight,
                y: previous.y + (position.y - previous.y) * weight)
        }
        smoothed = position
        return position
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
    private func lockedToAxis(_ travel: CGPoint, settings: Settings) -> CGPoint {
        guard settings.scrollAxisLock else { return travel }
        var travel = travel
        if scrollAxis == nil {
            scrollPending.x += travel.x
            scrollPending.y += travel.y
            guard hypot(scrollPending.x, scrollPending.y) >= settings.scrollAxisLockDistance else { return .zero }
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
