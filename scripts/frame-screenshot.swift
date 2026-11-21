#!/usr/bin/env swift
// Gives a shadowless window screenshot a hairline edge and a small soft
// shadow, so a light window does not melt into a light page. macOS's own
// window shadow does the same job with a much larger margin.
//
// Usage: swift scripts/frame-screenshot.swift <raw screenshot.png> <output.png>
//
// Run it on the raw capture, not on an image it has already framed.

import AppKit

let arguments = CommandLine.arguments
guard arguments.count == 3,
      let source = NSImage(contentsOfFile: arguments[1]),
      let image = source.cgImage(forProposedRect: nil, context: nil, hints: nil)
else {
    FileHandle.standardError.write(Data("usage: frame-screenshot.swift <raw screenshot.png> <output.png>\n".utf8))
    exit(1)
}

// Sizes follow the capture's scale: a Retina capture has twice the pixels.
let scale = CGFloat(image.width) / source.size.width
let margin = Int(28 * scale)
let width = image.width + margin * 2, height = image.height + margin * 2

let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
rep.size = NSSize(width: CGFloat(width) / scale, height: CGFloat(height) / scale)
let ctx = NSGraphicsContext(bitmapImageRep: rep)!.cgContext
let frame = CGRect(x: margin, y: margin, width: image.width, height: image.height)

// The shadows follow the window's own shape, rounded corners included,
// because they are cast by the image's transparency.
ctx.setShadow(offset: CGSize(width: 0, height: -5 * scale), blur: 18 * scale, color: CGColor(gray: 0, alpha: 0.22))
ctx.draw(image, in: frame)
ctx.setShadow(offset: .zero, blur: 1.2 * scale, color: CGColor(gray: 0, alpha: 0.45))
ctx.draw(image, in: frame)
ctx.setShadow(offset: .zero, blur: 0, color: nil)
ctx.draw(image, in: frame)

try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: arguments[2]))
print("Wrote \(arguments[2]) (\(width)x\(height))")
