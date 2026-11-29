#!/usr/bin/env swift
// Renders the app icon: the ñ the whole game is about, on a dark board with a caret.
// Run with: swift Scripts/make-icon.swift
import AppKit
import Foundation

let side = 1024
let canvas = NSRect(x: 0, y: 0, width: side, height: side)

guard
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: side,
        pixelsHigh: side,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )
else {
    fatalError("could not create the bitmap")
}
rep.size = canvas.size

NSGraphicsContext.saveGraphicsState()
guard let graphics = NSGraphicsContext(bitmapImageRep: rep) else { fatalError("no context") }
NSGraphicsContext.current = graphics

// Background: the app's dark board, lifted towards one corner.
NSGradient(colors: [
    NSColor(srgbRed: 0.055, green: 0.071, blue: 0.094, alpha: 1),
    NSColor(srgbRed: 0.110, green: 0.137, blue: 0.176, alpha: 1),
])?.draw(in: canvas, angle: -60)

let accent = NSColor(srgbRed: 0.369, green: 0.902, blue: 0.659, alpha: 1)

func draw(_ string: String, size: CGFloat, color: NSColor, centerY: CGFloat) {
    guard let font = NSFont(name: "Menlo-Bold", size: size) else { return }
    let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
    let measured = (string as NSString).size(withAttributes: attributes)
    (string as NSString).draw(
        at: NSPoint(
            x: (CGFloat(side) - measured.width) / 2,
            y: centerY - measured.height / 2
        ),
        withAttributes: attributes
    )
}

// The ñ in accent green, slightly above centre to leave room for the caret.
draw("ñ", size: 600, color: accent, centerY: 540)

// The caret: this is a typing trainer, not a dictionary.
accent.withAlphaComponent(0.9).setFill()
NSBezierPath(
    roundedRect: NSRect(x: 362, y: 296, width: 300, height: 24),
    xRadius: 6,
    yRadius: 6
).fill()

// Three perfect passes, as dots.
NSColor(white: 1, alpha: 0.22).setFill()
for index in 0..<3 {
    let dot = NSRect(x: 452 + CGFloat(index) * 54, y: 210, width: 20, height: 20)
    NSBezierPath(ovalIn: dot).fill()
}

NSGraphicsContext.restoreGraphicsState()

guard
    let png = rep.representation(using: .png, properties: [:]),
    let output = URL(string: "file://" + FileManager.default.currentDirectoryPath)?
        .appendingPathComponent("App/Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png")
else {
    fatalError("could not encode the PNG")
}

try FileManager.default.createDirectory(
    at: output.deletingLastPathComponent(),
    withIntermediateDirectories: true
)
try png.write(to: output)
print("wrote \(output.path) (\(png.count) bytes)")
