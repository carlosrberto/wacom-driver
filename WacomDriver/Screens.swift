import AppKit
import CoreGraphics
import Foundation

/// Maps the full tablet surface onto the bounding box of all active displays.
enum Screens {
    struct Display: Equatable {
        /// Stable across reboots and reconnections, unlike the display number.
        let id: String
        let frame: CGRect
    }

    private static var displays: [Display] = []
    private static var refreshedAt = 0.0

    private static func refreshIfStale(force: Bool = false) {
        let now = ProcessInfo.processInfo.systemUptime
        guard force || now - refreshedAt > 0.5 || displays.isEmpty else { return }
        refreshedAt = now

        var count: UInt32 = 0
        CGGetActiveDisplayList(0, nil, &count)
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        CGGetActiveDisplayList(count, &ids, &count)
        let found = ids.prefix(Int(count)).map { Display(id: identifier(of: $0), frame: CGDisplayBounds($0)) }
        guard !found.isEmpty, found != displays else { return }

        displays = found
        let area = combinedArea(of: found.map(\.frame))
        log("displays: \(found.count), combined area \(Int(area.width))x\(Int(area.height))")
    }

    /// A display's identifier for the settings: its UUID.
    static func identifier(of display: CGDirectDisplayID) -> String {
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(display)?.takeRetainedValue() else { return "\(display)" }
        return CFUUIDCreateString(nil, uuid) as String
    }

    /// The displays connected now, in the system's order.
    static func connected() -> [Display] {
        refreshIfStale(force: true)
        return displays
    }

    /// The mapping after `current` when cycling: all displays, then each one in turn.
    static func mapping(after current: String?) -> String? {
        let ids = connected().map(\.id)
        guard ids.count > 1 else { return nil }
        guard let current, let index = ids.firstIndex(of: current) else { return ids[0] }
        return index + 1 < ids.count ? ids[index + 1] : nil
    }

    /// Where the tablet position lands on screen. `display` limits the mapping
    /// to one display; nil, or a display that is not connected, uses all of them.
    static func point(x: Double, y: Double, display: String? = nil) -> CGPoint {
        refreshIfStale()
        let chosen = displays.filter { $0.id == display }
        return map(x: x, y: y, displays: (chosen.isEmpty ? displays : chosen).map(\.frame))
    }

    static func combinedArea(of displays: [CGRect]) -> CGRect {
        displays.dropFirst().reduce(displays.first ?? .zero) { $0.union($1) }
    }

    /// Maps a tablet position (in tablet units) onto the given display layout.
    static func map(x: Double, y: Double, displays: [CGRect]) -> CGPoint {
        let area = combinedArea(of: displays)
        let p = CGPoint(
            x: area.minX + CGFloat(x / Tablet.maxX) * area.width,
            y: area.minY + CGFloat(y / Tablet.maxY) * area.height)
        if displays.contains(where: { $0.contains(p) }) { return p }

        // The combined area has gaps when displays differ in size, and its far
        // edges lie just outside every display; snap to the nearest display.
        var best = p
        var bestDistance = CGFloat.infinity
        for r in displays {
            let c = CGPoint(
                x: min(max(p.x, r.minX), r.maxX - 1),
                y: min(max(p.y, r.minY), r.maxY - 1))
            let d = hypot(c.x - p.x, c.y - p.y)
            if d < bestDistance { best = c; bestDistance = d }
        }
        return best
    }
}
