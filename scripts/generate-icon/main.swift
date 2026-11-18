// Renders the app icon from WacomDriver/TabletIcon.swift into the asset
// catalog. Run with `make icon`.
//
// Usage: generate-icon <AppIcon.appiconset folder> [preview folder]

import AppKit

func png(pixels: Int, draw: (CGRect, CGContext) -> Void) -> Data {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!.cgContext
    // TabletIcon draws y-down; a bitmap context is y-up.
    ctx.translateBy(x: 0, y: CGFloat(pixels))
    ctx.scaleBy(x: 1, y: -1)
    draw(CGRect(x: 0, y: 0, width: pixels, height: pixels), ctx)
    return rep.representation(using: .png, properties: [:])!
}

let arguments = CommandLine.arguments
guard arguments.count >= 2 else {
    FileHandle.standardError.write(Data("usage: generate-icon <AppIcon.appiconset folder> [preview folder]\n".utf8))
    exit(1)
}
let iconset = URL(fileURLWithPath: arguments[1])
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

var images: [[String: String]] = []
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"
        try png(pixels: size * scale) { TabletIcon.drawAppIcon(in: $0, context: $1) }.write(to: iconset.appendingPathComponent(name))
        images.append(["idiom": "mac", "size": "\(size)x\(size)", "scale": "\(scale)x", "filename": name])
    }
}
let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
    .write(to: iconset.appendingPathComponent("Contents.json"))
print("Wrote \(images.count) icons to \(iconset.path)")

// Optional previews of the menu bar glyph, for checking it by eye.
if arguments.count >= 3 {
    let preview = URL(fileURLWithPath: arguments[2])
    try FileManager.default.createDirectory(at: preview, withIntermediateDirectories: true)
    for (name, pixels, background) in [("menubar-36.png", 36, false), ("menubar-large.png", 360, true)] {
        let data = png(pixels: pixels) { rect, ctx in
            if background {
                ctx.setFillColor(CGColor(gray: 0.95, alpha: 1))
                ctx.fill(rect)
            }
            let black = CGColor(gray: 0, alpha: 1)
            TabletIcon.drawGlyph(
                in: rect.insetBy(dx: rect.width / 18, dy: rect.width / 18), context: ctx,
                tablet: black, pen: black, detailed: false)
        }
        try data.write(to: preview.appendingPathComponent(name))
    }
}
