import SwiftUI

/// Whether the tablet is plugged in; shown in the settings header and the menu.
final class TabletStatus: ObservableObject {
    static let shared = TabletStatus()
    @Published var connected = false
}

struct SettingsView: View {
    enum Tab: String, CaseIterable, Identifiable {
        case pen = "Pen"
        case scrolling = "Scrolling"
        case tablet = "Tablet"

        var id: String { rawValue }
    }

    @ObservedObject var store: SettingsStore
    @ObservedObject var status: TabletStatus
    @State private var tab: Tab
    /// Bumped when displays are connected or removed, to rebuild the display list.
    @State private var displayChanges = 0
    @State private var startsAtLogin = LoginItem().isEnabled

    init(store: SettingsStore, status: TabletStatus, tab: Tab = .pen) {
        self.store = store
        self.status = status
        _tab = State(initialValue: tab)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            header

            Picker("Section", selection: $tab) {
                ForEach(Tab.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 360)
            .frame(maxWidth: .infinity)

            Group {
                switch tab {
                case .pen: penTab
                case .scrolling: scrollingTab
                case .tablet: tabletTab
                }
            }
            // Every tab gets the height of the tallest, so the window does
            // not change size when switching.
            .frame(height: 366, alignment: .top)

            HStack {
                Toggle("Start at login", isOn: Binding(get: { startsAtLogin }, set: setStartsAtLogin))
                    .toggleStyle(.switch)
                    .disabled(!LoginItem().canEnable)
                if !LoginItem().canEnable {
                    Text("Available in the copy installed in Applications.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Restore Defaults") { store.settings = Settings() }
                    .disabled(store.settings == Settings())
            }
        }
        .padding(24)
        .frame(width: 840)
        .fixedSize(horizontal: false, vertical: true)
        .onReceive(NotificationCenter.default.publisher(
            for: NSApplication.didChangeScreenParametersNotification)) { _ in displayChanges += 1 }
    }

    /// Writes or removes the launch agent. Turning it off takes effect at
    /// the next login; this copy keeps running.
    private func setStartsAtLogin(_ on: Bool) {
        let item = LoginItem()
        do {
            if on { try item.enable() } else { try item.disable() }
        } catch {
            log("start at login: \(error.localizedDescription)")
        }
        startsAtLogin = item.isEnabled
    }

    // MARK: Tabs

    private var penTab: some View {
        columns {
            Card("Pen buttons") {
                PickerRow(title: "Upper button", selection: $store.settings.upperButton)
                Divider()
                PickerRow(title: "Lower button", selection: $store.settings.lowerButton)
            }
            Card("Double-clicking") {
                SliderRow(
                    title: "Distance", value: $store.settings.doubleClickSlop,
                    range: 0.5...6, step: 0.1, format: "%.1f", unit: "mm",
                    help: "How close two quick taps must be to count as a double-click. "
                        + "Lower it if quick clicks on nearby items stick.")
                Divider()
                SliderRow(
                    title: "Double-tap time", value: $store.settings.doubleTapTime,
                    range: 0.1...0.5, step: 0.01, format: "%.2f", unit: "s",
                    help: "How soon the second tap must follow the first to use that distance. "
                        + "Later than this, it has to land back on the same spot.")
            }
        } right: {
            Card("Clicking and dragging") {
                SliderRow(
                    title: "Drag threshold", value: $store.settings.clickSlop,
                    range: 0.1...3, step: 0.05, format: "%.2f", unit: "mm",
                    help: "How far the pen must move during a press before a drag starts. "
                        + "Raise it if clicks turn into drags.")
                Divider()
                SliderRow(
                    title: "Quick-tap time", value: $store.settings.tapTime,
                    range: 0...0.4, step: 0.01, format: "%.2f", unit: "s",
                    help: "For this long after the tip touches, the quick-tap tolerance applies instead. "
                        + "Lower it if drags start late.")
                Divider()
                SliderRow(
                    title: "Quick-tap tolerance", value: $store.settings.tapSlop,
                    range: 0.5...5, step: 0.1, format: "%.1f", unit: "mm",
                    help: "How far the pen may slide during a quick tap and still count as a click.")
            }
        }
    }

    private var scrollingTab: some View {
        columns {
            Card("Speed") {
                SliderRow(
                    title: "Vertical", value: $store.settings.scrollSpeed,
                    range: 10...200, step: 5, format: "%.0f", unit: "",
                    help: "Hold the scroll button and drag the pen on the tablet to scroll.")
                Divider()
                SliderRow(
                    title: "Horizontal", value: $store.settings.scrollSpeedHorizontal,
                    range: 10...200, step: 5, format: "%.0f", unit: "",
                    help: "How fast the content moves sideways.")
            }
        } right: {
            Card("Direction") {
                ToggleRow(
                    title: "Reverse direction", isOn: $store.settings.scrollInverted,
                    help: "Off: the content follows the pen. On: it moves the other way, like a scroll bar.")
                Divider()
                ToggleRow(
                    title: "Lock to one direction", isOn: $store.settings.scrollAxisLock,
                    help: "Scroll only up and down or only sideways, whichever way the pen starts moving.")
                Divider()
                SliderRow(
                    title: "Lock after", value: $store.settings.scrollAxisLockDistance,
                    range: 0.2...3, step: 0.1, format: "%.1f", unit: "mm",
                    help: "How far the pen travels before the direction is picked. "
                        + "Raise it if the lock picks the wrong one.")
                    .disabled(!store.settings.scrollAxisLock)
            }
        }
    }

    private var tabletTab: some View {
        columns {
            Card("Mapping") {
                HStack {
                    Text("Display")
                    Spacer()
                    Picker("Display", selection: $store.settings.mappedDisplay) {
                        ForEach(displayChoices, id: \.id) { Text($0.name).tag($0.id) }
                    }
                    .labelsHidden()
                    .fixedSize()
                    .id(displayChanges)
                }
                Divider()
                ToggleRow(
                    title: "Left-handed", isOn: $store.settings.leftHanded,
                    help: "For the tablet turned half a turn, with its buttons on the other side.")
                Divider()
                SliderRow(
                    title: "Smoothing", value: $store.settings.smoothing,
                    range: 0...0.9, step: 0.05, format: "%.2f", unit: "",
                    help: "Steadies the cursor against a shaky hand. Higher values make it trail the pen.")
            }
        } right: {
            Card("Tablet buttons") {
                ForEach(0..<Tablet.buttonCount, id: \.self) { index in
                    if index > 0 { Divider() }
                    TabletButtonRow(number: index + 1, binding: $store.settings.tabletButtons[index])
                }
            }
            Text("Buttons are numbered from left to right. Holding the two outer ones together for a few "
                + "seconds switches the tablet to Android mode; that is built into the tablet.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 4)
        }
    }

    private func columns(
        @ViewBuilder left: () -> some View, @ViewBuilder right: () -> some View
    ) -> some View {
        HStack(alignment: .top, spacing: 22) {
            VStack(alignment: .leading, spacing: 22) { left() }.frame(maxWidth: .infinity)
            VStack(alignment: .leading, spacing: 22) { right() }.frame(maxWidth: .infinity)
        }
    }

    /// "All displays", each connected display, and the saved one if it is unplugged.
    private var displayChoices: [(id: String?, name: String)] {
        var choices: [(id: String?, name: String)] = [(nil, "All displays")]
        for screen in NSScreen.screens {
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
            else { continue }
            choices.append((Screens.identifier(of: CGDirectDisplayID(number.uint32Value)), screen.localizedName))
        }
        if let saved = store.settings.mappedDisplay, !choices.contains(where: { $0.id == saved }) {
            choices.append((saved, "Disconnected display (using all)"))
        }
        return choices
    }

    private var header: some View {
        HStack(spacing: 14) {
            Image(nsImage: TabletIcon.logo(size: 52))
                .frame(width: 52, height: 52)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("Wacom Driver")
                    .font(.title2.weight(.semibold))
                Text("Unofficial driver for the Intuos BT S. Not affiliated with or endorsed by Wacom.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            HStack(spacing: 6) {
                Circle()
                    .fill(status.connected ? Color.green : Color.secondary.opacity(0.6))
                    .frame(width: 8, height: 8)
                Text(status.connected ? "Tablet connected" : "Tablet not connected")
                    .font(.callout)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(Color.primary.opacity(0.06)))
        }
    }
}

/// A titled group of rows, in the style of a grouped settings form.
private struct Card<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
                .padding(.leading, 4)
            VStack(alignment: .leading, spacing: 10) {
                content
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.05)))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.primary.opacity(0.08)))
        }
    }
}

private struct PickerRow: View {
    let title: String
    @Binding var selection: PenButtonAction

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            Picker(title, selection: $selection) {
                ForEach(PenButtonAction.allCases) { Text($0.label).tag($0) }
            }
            .labelsHidden()
            .fixedSize()
        }
    }
}

private struct TabletButtonRow: View {
    let number: Int
    @Binding var binding: TabletButtonBinding

    var body: some View {
        HStack {
            Text("Button \(number)")
            Spacer()
            if binding.action == .shortcut {
                ShortcutRecorder(shortcut: $binding.shortcut)
            }
            Picker("Button \(number)", selection: $binding.action) {
                ForEach(TabletButtonAction.groups.indices, id: \.self) { group in
                    if group > 0 { Divider() }
                    ForEach(TabletButtonAction.groups[group]) { Text($0.label).tag($0) }
                }
            }
            .labelsHidden()
            .fixedSize()
        }
    }
}

/// A button that shows a shortcut and, when clicked, records the next key
/// pressed. Escape cancels; Delete clears.
private struct ShortcutRecorder: View {
    @Binding var shortcut: KeyCombo?
    @State private var monitor: Any?

    var body: some View {
        Button(monitor != nil ? "Press keys…" : (shortcut?.display ?? "Record…")) {
            monitor == nil ? start() : stop()
        }
        .frame(minWidth: 96)
        .help("Click, then press the shortcut. Escape cancels; Delete clears.")
        .onDisappear(perform: stop)
    }

    private func start() {
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let modifiers = event.modifierFlags.intersection([.command, .shift, .option, .control])
            if event.keyCode == 53 && modifiers.isEmpty {
                // Escape: leave the shortcut as it was.
            } else if event.keyCode == 51 && modifiers.isEmpty {
                shortcut = nil
            } else {
                shortcut = KeyCombo(event: event)
            }
            stop()
            return nil
        }
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }
}

extension KeyCombo {
    /// Names for keys that have no printable character of their own.
    private static let keyNames: [UInt16: String] = [
        36: "↩", 48: "⇥", 49: "Space", 51: "⌫", 53: "⎋", 117: "⌦",
        123: "←", 124: "→", 125: "↓", 126: "↑",
        115: "Home", 119: "End", 116: "Page Up", 121: "Page Down",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6",
        98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
    ]

    init(event: NSEvent) {
        let flags = event.modifierFlags
        self.init(
            keyCode: event.keyCode,
            command: flags.contains(.command), shift: flags.contains(.shift),
            option: flags.contains(.option), control: flags.contains(.control),
            label: Self.keyNames[event.keyCode]
                ?? event.charactersIgnoringModifiers?.uppercased()
                ?? "Key \(event.keyCode)")
    }
}

private struct ToggleRow: View {
    let title: String
    @Binding var isOn: Bool
    let help: String

    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                Text(help)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Toggle(title, isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
        }
    }
}

private struct SliderRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let format: String
    let unit: String
    let help: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                Spacer()
                Text(String(format: format, value) + (unit.isEmpty ? "" : " \(unit)"))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            // No `step:` here, which would draw a tick mark for every step;
            // the value is rounded to the step instead.
            Slider(
                value: Binding(
                    get: { value },
                    set: { value = min(max(($0 / step).rounded() * step, range.lowerBound), range.upperBound) }),
                in: range)
                .labelsHidden()
                .accessibilityLabel(title)
            Text(help)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
