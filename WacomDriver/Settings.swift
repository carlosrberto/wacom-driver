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
    /// Keep each scroll to the axis the pen starts moving along.
    var scrollAxisLock = true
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

    init() {}

    /// Missing keys keep their defaults, so settings survive new versions.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Settings()
        upperButton = try c.decodeIfPresent(PenButtonAction.self, forKey: .upperButton) ?? d.upperButton
        lowerButton = try c.decodeIfPresent(PenButtonAction.self, forKey: .lowerButton) ?? d.lowerButton
        scrollSpeed = try c.decodeIfPresent(Double.self, forKey: .scrollSpeed) ?? d.scrollSpeed
        scrollSpeedHorizontal = try c.decodeIfPresent(Double.self, forKey: .scrollSpeedHorizontal) ?? d.scrollSpeedHorizontal
        scrollAxisLock = try c.decodeIfPresent(Bool.self, forKey: .scrollAxisLock) ?? d.scrollAxisLock
        clickSlop = try c.decodeIfPresent(Double.self, forKey: .clickSlop) ?? d.clickSlop
        tapTime = try c.decodeIfPresent(Double.self, forKey: .tapTime) ?? d.tapTime
        tapSlop = try c.decodeIfPresent(Double.self, forKey: .tapSlop) ?? d.tapSlop
        doubleClickSlop = try c.decodeIfPresent(Double.self, forKey: .doubleClickSlop) ?? d.doubleClickSlop
        doubleTapTime = try c.decodeIfPresent(Double.self, forKey: .doubleTapTime) ?? d.doubleTapTime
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
