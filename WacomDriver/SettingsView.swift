import SwiftUI

/// Whether the tablet is plugged in; shown in the settings header and the menu.
final class TabletStatus: ObservableObject {
    static let shared = TabletStatus()
    @Published var connected = false
}

struct SettingsView: View {
    @ObservedObject var store: SettingsStore
    @ObservedObject var status: TabletStatus

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            header

            HStack(alignment: .top, spacing: 22) {
                VStack(spacing: 22) {
                    Card("Pen buttons") {
                        PickerRow(title: "Upper button", selection: $store.settings.upperButton)
                        Divider()
                        PickerRow(title: "Lower button", selection: $store.settings.lowerButton)
                    }
                    Card("Scrolling") {
                        SliderRow(
                            title: "Vertical speed", value: $store.settings.scrollSpeed,
                            range: 10...200, step: 5, format: "%.0f", unit: "",
                            help: "Hold the scroll button and drag the pen on the tablet to scroll.")
                        Divider()
                        SliderRow(
                            title: "Horizontal speed", value: $store.settings.scrollSpeedHorizontal,
                            range: 10...200, step: 5, format: "%.0f", unit: "",
                            help: "How fast the content moves sideways.")
                        Divider()
                        ToggleRow(
                            title: "Lock to one direction", isOn: $store.settings.scrollAxisLock,
                            help: "Scroll only up and down or only sideways, whichever way the pen starts moving.")
                    }
                }
                .frame(maxWidth: .infinity)

                VStack(spacing: 22) {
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
                    Card("Double-clicking") {
                        SliderRow(
                            title: "Distance", value: $store.settings.doubleClickSlop,
                            range: 0.5...6, step: 0.1, format: "%.1f", unit: "mm",
                            help: "How close two quick taps must be to count as a double-click. Lower it if quick clicks on nearby items stick.")
                        Divider()
                        SliderRow(
                            title: "Double-tap time", value: $store.settings.doubleTapTime,
                            range: 0.1...0.5, step: 0.01, format: "%.2f", unit: "s",
                            help: "How soon the second tap must follow the first to use that distance. "
                                + "Later than this, it has to land back on the same spot.")
                    }
                }
                .frame(maxWidth: .infinity)
            }

            HStack {
                Spacer()
                Button("Restore Defaults") { store.settings = Settings() }
                    .disabled(store.settings == Settings())
            }
        }
        .padding(24)
        .frame(width: 840)
        .fixedSize(horizontal: false, vertical: true)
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
