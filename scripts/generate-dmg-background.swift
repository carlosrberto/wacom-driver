#!/usr/bin/env swift
// Generates the background image for the drag-to-Applications DMG
// (scripts/dmg-background.png). Matches the app icon's look: a dark slate
// gradient with a white and amber arrow. Rendered at 2x (1320x840) for a
// 660x420-point DMG window, so it stays crisp on Retina displays.

import AppKit

// Window is 660x420 points; render at 2x.
let scale: CGFloat = 2
let wPt: CGFloat = 660, hPt: CGFloat = 420
let pxW = Int(wPt * scale), pxH = Int(hPt * scale)

let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: pxW, pixelsHigh: pxH,
    bitsPerSample: 8, samplesPerPixel: 4,
    hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0, bitsPerPixel: 0
)!
// Point size = 660x420 with a 1320x840 pixel backing → the PNG is tagged as
// 2x (144 DPI), so Finder renders it as a crisp Retina background that fills
// the 660x420 window (rather than showing only the top-left quarter at 1x).
rep.size = NSSize(width: wPt, height: hPt)

NSGraphicsContext.saveGraphicsState()
let gctx = NSGraphicsContext(bitmapImageRep: rep)!
NSGraphicsContext.current = gctx
let ctx = gctx.cgContext
// The context already maps user space (660x420 points) onto the 1320x840
// backing, so we draw in point coordinates directly (origin bottom-left).

let amber = CGColor(red: 1.0, green: 0.72, blue: 0.26, alpha: 1.0)

// === Slate gradient background (matches the icon) ===
let cs = CGColorSpaceCreateDeviceRGB()
let bgColors = [
    CGColor(red: 0.20, green: 0.22, blue: 0.30, alpha: 1.0),
    CGColor(red: 0.09, green: 0.10, blue: 0.15, alpha: 1.0)
] as CFArray
if let g = CGGradient(colorsSpace: cs, colors: bgColors, locations: [0.0, 1.0]) {
    ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: hPt), end: CGPoint(x: wPt, y: 0), options: [])
}

// === Arrow pointing from the app toward the Applications folder ===
// Icon slots sit at (165, ~210) and (495, ~210) in window points; the arrow
// lives in the gap between them, vertically centered.
let ay: CGFloat = 210
let aStart: CGFloat = 258, aEnd: CGFloat = 402
ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.55))
ctx.setLineWidth(5)
ctx.setLineCap(.round)
ctx.move(to: CGPoint(x: aStart, y: ay))
ctx.addLine(to: CGPoint(x: aEnd - 8, y: ay))
ctx.strokePath()
// Arrowhead (amber, echoing the pen in the icon)
ctx.setFillColor(amber)
ctx.move(to: CGPoint(x: aEnd + 10, y: ay))
ctx.addLine(to: CGPoint(x: aEnd - 14, y: ay + 12))
ctx.addLine(to: CGPoint(x: aEnd - 14, y: ay - 12))
ctx.closePath()
ctx.fillPath()

// === Text ===
func draw(_ text: String, font: NSFont, color: NSColor, centerYFromTop: CGFloat) {
    let para = NSMutableParagraphStyle()
    para.alignment = .center
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: para]
    let size = (text as NSString).size(withAttributes: attrs)
    // Convert "center Y from top" to a bottom-left rect origin.
    let yFromBottom = hPt - centerYFromTop - size.height / 2
    (text as NSString).draw(in: CGRect(x: 0, y: yFromBottom, width: wPt, height: size.height), withAttributes: attrs)
}

draw("Wacom Driver", font: .systemFont(ofSize: 30, weight: .semibold), color: .white, centerYFromTop: 64)
draw("Drag Wacom Driver onto the Applications folder to install",
     font: .systemFont(ofSize: 13, weight: .regular),
     color: NSColor(calibratedWhite: 1, alpha: 0.55), centerYFromTop: 372)

NSGraphicsContext.restoreGraphicsState()

guard let png = rep.representation(using: .png, properties: [:]) else {
    fputs("Failed to render PNG\n", stderr); exit(1)
}
let out = "scripts/dmg-background.png"
try png.write(to: URL(fileURLWithPath: out))
print("DMG background written to \(out) (\(pxW)x\(pxH))")
