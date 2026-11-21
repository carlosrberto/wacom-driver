import CoreGraphics

/// Turns presses of the four buttons on the tablet into the actions assigned
/// to them in the settings.
final class TabletButtons {
    private let output: PointerOutput
    private let currentSettings: () -> Settings
    /// Actions the app carries out itself: `.openSettings` and `.nextDisplay`.
    private let onAppAction: (TabletButtonAction) -> Void

    /// The binding each held button was pressed with. A release undoes that
    /// one, even if the settings changed while the button was down.
    private var held: [Int: TabletButtonBinding] = [:]

    init(
        output: PointerOutput,
        settings: @escaping () -> Settings = { SettingsStore.shared.settings },
        onAppAction: @escaping (TabletButtonAction) -> Void
    ) {
        self.output = output
        self.currentSettings = settings
        self.onAppAction = onAppAction
    }

    /// `mask` has one bit per button, set while it is down.
    func handle(_ mask: UInt8) {
        let bindings = currentSettings().tabletButtons
        for index in 0..<Tablet.buttonCount {
            let isDown = mask & (1 << index) != 0
            if isDown, held[index] == nil, index < bindings.count {
                held[index] = bindings[index]
                press(bindings[index])
            } else if !isDown, let binding = held.removeValue(forKey: index) {
                release(binding)
            }
        }
    }

    /// Releases anything still held, e.g. when the tablet is unplugged.
    func releaseAll() {
        handle(0)
    }

    private func press(_ binding: TabletButtonBinding) {
        switch binding.action {
        case .none:
            break
        case .shortcut:
            if let combo = binding.shortcut { output.key(combo, down: true) }
        case .holdShift, .holdCommand, .holdOption, .holdControl:
            output.setHeldModifiers(heldModifiers())
        case .middleClick:
            output.click(.center, count: 1)
        case .rightClick:
            output.click(.right, count: 1)
        case .doubleClick:
            output.click(.left, count: 2)
        case .openSettings, .nextDisplay:
            onAppAction(binding.action)
        }
    }

    private func release(_ binding: TabletButtonBinding) {
        switch binding.action {
        case .shortcut:
            if let combo = binding.shortcut { output.key(combo, down: false) }
        case .holdShift, .holdCommand, .holdOption, .holdControl:
            output.setHeldModifiers(heldModifiers())
        default:
            break
        }
    }

    private func heldModifiers() -> CGEventFlags {
        var flags: CGEventFlags = []
        for binding in held.values {
            switch binding.action {
            case .holdShift: flags.insert(.maskShift)
            case .holdCommand: flags.insert(.maskCommand)
            case .holdOption: flags.insert(.maskAlternate)
            case .holdControl: flags.insert(.maskControl)
            default: break
            }
        }
        return flags
    }
}
