import Combine
import Foundation

enum PenButtonAction: String, Codable, CaseIterable, Identifiable {
    case rightClick, middleClick, scroll, none

    var id: String { rawValue }
    var label: String {
        switch self {
        case .rightClick: return "Right click"
        case .middleClick: return "Middle click"
        case .scroll: return "Scroll"
        case .none: return "Nothing"
        }
    }
}

/// What one of the four buttons on the tablet does.
enum TabletButtonAction: String, Codable, CaseIterable, Identifiable {
    case none
    case shortcut
    case holdShift, holdCommand, holdOption, holdControl
    case middleClick, rightClick, doubleClick
    case openSettings, nextDisplay

    var id: String { rawValue }
    var label: String {
        switch self {
        case .none: return "Nothing"
        case .shortcut: return "Keyboard shortcut"
        case .holdShift: return "Hold Shift"
        case .holdCommand: return "Hold Command"
        case .holdOption: return "Hold Option"
        case .holdControl: return "Hold Control"
        case .middleClick: return "Middle click"
        case .rightClick: return "Right click"
        case .doubleClick: return "Double-click"
        case .openSettings: return "Open settings"
        case .nextDisplay: return "Switch display"
        }
    }

    /// The groups the settings picker shows, in order.
    static let groups: [[TabletButtonAction]] = [
        [.none],
        [.shortcut],
        [.holdShift, .holdCommand, .holdOption, .holdControl],
        [.middleClick, .rightClick, .doubleClick],
        [.openSettings, .nextDisplay],
    ]
}

/// A key with its modifiers, as recorded in the settings window.
struct KeyCombo: Codable, Equatable {
    var keyCode: UInt16
    var command = false
    var shift = false
    var option = false
    var control = false
    /// What the key is called, for display; the key code is what gets sent.
    var label: String

    var display: String {
        (control ? "⌃" : "") + (option ? "⌥" : "") + (shift ? "⇧" : "") + (command ? "⌘" : "") + label
    }
}

struct TabletButtonBinding: Codable, Equatable {
    var action = TabletButtonAction.none
    /// Used when `action` is `.shortcut`; kept when another action is chosen,
    /// so switching back does not lose it.
    var shortcut: KeyCombo?
}

/// Distances are millimetres of pen travel on the tablet, so they do not
/// change with the display layout.
struct Settings: Codable, Equatable {
    var upperButton = PenButtonAction.rightClick
    var lowerButton = PenButtonAction.scroll

    /// Points scrolled per millimetre of pen travel, up and down.
    var scrollSpeed = 45.0
    /// The same, sideways. Faster by default: content that scrolls sideways is
    /// usually wide, and the tablet is mapped across more points that way.
    var scrollSpeedHorizontal = 100.0
    /// Off: the content follows the pen. On: it moves against it.
    var scrollInverted = false
    /// Keep each scroll to the axis the pen starts moving along.
    var scrollAxisLock = true
    /// How far the pen travels before a locked scroll picks its axis.
    var scrollAxisLockDistance = 1.0

    /// A pen tip never lands perfectly still, so the cursor is held at the
    /// press point until the pen moves further than this.
    var clickSlop = 0.75
    /// A tap is over quickly, so for the first `tapTime` seconds of a press
    /// the pen may move up to `tapSlop` instead.
    var tapTime = 0.15
    var tapSlop = 1.5
    /// How close two quick taps must be to count as a double-click.
    var doubleClickSlop = 2.5
    /// How soon after the first press a tap still counts as a quick double-tap.
    /// Later than this, a tap has to come back to the same spot.
    var doubleTapTime = 0.3

    /// The display the tablet maps onto (`Screens.Display.id`); nil for all of them.
    var mappedDisplay: String?
    /// The tablet turned half a turn, with its buttons on the other side.
    var leftHanded = false
    /// 0 follows the pen exactly; towards 1 the cursor is steadier and lags more.
    var smoothing = 0.0

    /// The four buttons on the tablet, left to right.
    var tabletButtons = [TabletButtonBinding](repeating: TabletButtonBinding(), count: Tablet.buttonCount)

    init() {}

    /// Missing keys keep their defaults, so settings survive new versions.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Settings()
        func value<T: Decodable>(_ key: CodingKeys, _ fallback: T) throws -> T {
            try c.decodeIfPresent(T.self, forKey: key) ?? fallback
        }
        upperButton = try value(.upperButton, d.upperButton)
        lowerButton = try value(.lowerButton, d.lowerButton)
        scrollSpeed = try value(.scrollSpeed, d.scrollSpeed)
        scrollSpeedHorizontal = try value(.scrollSpeedHorizontal, d.scrollSpeedHorizontal)
        scrollInverted = try value(.scrollInverted, d.scrollInverted)
        scrollAxisLock = try value(.scrollAxisLock, d.scrollAxisLock)
        scrollAxisLockDistance = try value(.scrollAxisLockDistance, d.scrollAxisLockDistance)
        clickSlop = try value(.clickSlop, d.clickSlop)
        tapTime = try value(.tapTime, d.tapTime)
        tapSlop = try value(.tapSlop, d.tapSlop)
        doubleClickSlop = try value(.doubleClickSlop, d.doubleClickSlop)
        doubleTapTime = try value(.doubleTapTime, d.doubleTapTime)
        mappedDisplay = try c.decodeIfPresent(String.self, forKey: .mappedDisplay)
        leftHanded = try value(.leftHanded, d.leftHanded)
        smoothing = try value(.smoothing, d.smoothing)
        // Always one binding per button, whatever the file holds.
        let saved = try value(.tabletButtons, d.tabletButtons)
        tabletButtons = (0..<Tablet.buttonCount).map { $0 < saved.count ? saved[$0] : TabletButtonBinding() }
    }
}

/// Holds the live settings and keeps them saved to disk.
final class SettingsStore: ObservableObject {
    static let shared = SettingsStore()

    @Published var settings: Settings {
        didSet { if settings != oldValue { save() } }
    }

    let fileURL: URL = FileManager.default
        .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("WacomDriver/settings.json")

    private init() {
        if let data = try? Data(contentsOf: fileURL),
           let saved = try? JSONDecoder().decode(Settings.self, from: data) {
            settings = saved
        } else {
            settings = Settings()
        }
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(settings).write(to: fileURL, options: .atomic)
        } catch {
            log("could not save settings: \(error.localizedDescription)")
        }
    }
}
