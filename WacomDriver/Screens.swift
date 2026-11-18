import CoreGraphics
import Foundation

/// Maps the full tablet surface onto the bounding box of all active displays.
enum Screens {
    private static var displays: [CGRect] = []
    private static var refreshedAt = 0.0

    private static func refreshIfStale() {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - refreshedAt > 0.5 || displays.isEmpty else { return }
        refreshedAt = now

        var count: UInt32 = 0
        CGGetActiveDisplayList(0, nil, &count)
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        CGGetActiveDisplayList(count, &ids, &count)
        let rects = ids.prefix(Int(count)).map { CGDisplayBounds($0) }
        guard !rects.isEmpty, rects != displays else { return }

        displays = rects
        let area = combinedArea(of: rects)
        log("displays: \(rects.count), combined area \(Int(area.width))x\(Int(area.height))")
    }

    /// Where the tablet position lands on the currently connected displays.
    static func point(x: Double, y: Double) -> CGPoint {
        refreshIfStale()
        return map(x: x, y: y, displays: displays)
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
