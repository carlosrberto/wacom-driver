import AppKit

/// The app's artwork, drawn in code: a tablet with its side buttons and a pen
/// across its corner.
/// Used for the menu bar item, and by scripts/generate-icon to produce the
/// app icon. All drawing here uses y-down coordinates.
enum TabletIcon {
    /// `detailed` adds the side buttons and the active-area corner marks, which
    /// only read at larger sizes.
    static func drawGlyph(
        in rect: CGRect, context ctx: CGContext, tablet: CGColor, pen: CGColor, detailed: Bool
    ) {
        let unit = rect.width
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }

        ctx.saveGState()
        // A layer of its own, so the gap cut around the pen does not cut
        // through whatever is behind the glyph.
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)

        // The small version sits on whole points with a 1.5 pt line at menu bar
        // size, so its edges stay sharp instead of blurring across pixels.
        let line = detailed ? 0.085 * unit : 0.09375 * unit
        let origin = point(0.04, 0.32)
        var outer = CGRect(x: origin.x, y: origin.y, width: 0.92 * rect.width, height: 0.62 * rect.height)
        if !detailed {
            outer = CGRect(
                x: outer.minX.rounded(), y: outer.minY.rounded(),
                width: outer.width.rounded(), height: outer.height.rounded())
        }
        let body = outer.insetBy(dx: line / 2, dy: line / 2)
        ctx.setStrokeColor(tablet)
        ctx.setLineWidth(line)
        ctx.addPath(CGPath(roundedRect: body, cornerWidth: 0.11 * unit, cornerHeight: 0.11 * unit, transform: nil))
        ctx.strokePath()

        if detailed {
            // The column of buttons down the tablet's left side. Left out of
            // the small version, where three dots turn into a grey smudge.
            ctx.setFillColor(tablet)
            let dot = 0.036 * unit
            for y in [0.47, 0.63, 0.79] as [CGFloat] {
                let centre = point(0.215, y)
                ctx.fillEllipse(in: CGRect(x: centre.x - dot, y: centre.y - dot, width: dot * 2, height: dot * 2))
            }
        }

        if detailed {
            // Corner marks of the active area.
            let area = CGRect(
                x: point(0.33, 0.46).x, y: point(0.33, 0.46).y,
                width: 0.50 * rect.width, height: 0.34 * rect.height)
            let arm = 0.085 * unit
            ctx.setLineWidth(0.042 * unit)
            ctx.setLineCap(.round)
            for (corner, dx, dy) in [
                (CGPoint(x: area.minX, y: area.minY), 1.0, 1.0),
                (CGPoint(x: area.minX, y: area.maxY), 1.0, -1.0),
                (CGPoint(x: area.maxX, y: area.maxY), -1.0, -1.0),
            ] as [(CGPoint, CGFloat, CGFloat)] {
                ctx.move(to: CGPoint(x: corner.x + arm * dx, y: corner.y))
                ctx.addLine(to: corner)
                ctx.addLine(to: CGPoint(x: corner.x, y: corner.y + arm * dy))
                ctx.strokePath()
            }
        }

        let top = point(0.90, 0.07)
        let tip = point(0.47, 0.66)
        let length = hypot(tip.x - top.x, tip.y - top.y)
        let along = CGPoint(x: (tip.x - top.x) / length, y: (tip.y - top.y) / length)
        let across = CGPoint(x: -along.y, y: along.x)
        let half = 0.07 * unit
        let shoulder = CGPoint(x: top.x + along.x * length * 0.72, y: top.y + along.y * length * 0.72)
        func offset(_ p: CGPoint, _ side: CGFloat) -> CGPoint {
            CGPoint(x: p.x + across.x * half * side, y: p.y + across.y * half * side)
        }

        let penPath = CGMutablePath()
        penPath.move(to: offset(top, 1))
        penPath.addLine(to: offset(shoulder, 1))
        penPath.addLine(to: tip)
        penPath.addLine(to: offset(shoulder, -1))
        penPath.addLine(to: offset(top, -1))
        penPath.closeSubpath()
        // Overlapping the body the other way round leaves a thin gap, which
        // reads as the cap at the end of the pen.
        penPath.addEllipse(in: CGRect(x: top.x - half, y: top.y - half, width: half * 2, height: half * 2))

        // Clear a margin around the pen so it reads as lying over the tablet.
        ctx.setBlendMode(.clear)
        ctx.setLineJoin(.round)
        ctx.setLineWidth(0.13 * unit)
        ctx.addPath(penPath)
        ctx.drawPath(using: .fillStroke)

        ctx.setBlendMode(.normal)
        ctx.setFillColor(pen)
        ctx.addPath(penPath)
        ctx.fillPath()

        ctx.endTransparencyLayer()
        ctx.restoreGState()
    }

    /// The glyph on a dark rounded tile. The app icon keeps the margins macOS
    /// app icons use; `fullBleed` fills the rectangle instead.
    static func drawAppIcon(in rect: CGRect, context ctx: CGContext, fullBleed: Bool = false) {
        let tile = fullBleed ? rect : rect.insetBy(dx: rect.width * 0.098, dy: rect.height * 0.098)
        let radius = tile.width * 0.2237

        ctx.saveGState()
        ctx.addPath(CGPath(roundedRect: tile, cornerWidth: radius, cornerHeight: radius, transform: nil))
        ctx.clip()
        let colors = [
            CGColor(red: 0.24, green: 0.27, blue: 0.36, alpha: 1),
            CGColor(red: 0.09, green: 0.10, blue: 0.15, alpha: 1),
        ] as CFArray
        if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
            ctx.drawLinearGradient(
                gradient,
                start: CGPoint(x: tile.midX, y: tile.minY), end: CGPoint(x: tile.midX, y: tile.maxY),
                options: [])
        }
        ctx.restoreGState()

        let inset = tile.width * 0.15
        drawGlyph(
            in: tile.insetBy(dx: inset, dy: inset), context: ctx,
            tablet: CGColor(red: 1, green: 1, blue: 1, alpha: 0.95),
            pen: CGColor(red: 1.0, green: 0.72, blue: 0.26, alpha: 1), detailed: true)
    }

    /// The logo shown inside the app's own windows. Drawn here instead of
    /// using the app icon, which macOS re-frames with its own border.
    static func logo(size: CGFloat) -> NSImage {
        NSImage(size: NSSize(width: size, height: size), flipped: true) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            drawAppIcon(in: rect, context: ctx, fullBleed: true)
            return true
        }
    }

    /// Template image for the menu bar; macOS colours it for light and dark.
    static func menuBarImage() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let black = CGColor(gray: 0, alpha: 1)
            drawGlyph(in: rect.insetBy(dx: 1, dy: 1), context: ctx, tablet: black, pen: black, detailed: false)
            return true
        }
        image.isTemplate = true
        return image
    }
}
