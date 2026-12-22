// Draws the app icon. Usage: swift make_icon.swift <output.png> <pixels>
import AppKit

let arguments = CommandLine.arguments
let pixels = Int(arguments[2])!
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                              bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                              colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
let context = NSGraphicsContext.current!.cgContext
context.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)   // draw on a 1024 grid

func color(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

func capsule(_ rect: NSRect) -> NSBezierPath {
    let radius = min(rect.width, rect.height) / 2
    return NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
}

// Rounded-square plate with the standard macOS margin and drop shadow.
let plate = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824),
                         xRadius: 186, yRadius: 186)
context.saveGState()
context.setShadow(offset: CGSize(width: 0, height: -12 * CGFloat(pixels) / 1024),
                  blur: 28 * CGFloat(pixels) / 1024, color: color(0x000000, 0.3).cgColor)
color(0x2B2466).setFill()
plate.fill()
context.restoreGState()
NSGradient(starting: color(0x241E57), ending: color(0x5B4BD6))!.draw(in: plate, angle: 90)

// Three faders at different levels, one per app.
let bottom: CGFloat = 250, height: CGFloat = 524
for (x, level, tint) in [(322.0, 0.68, 0x4FE3C1), (512.0, 0.36, 0xFFB454), (702.0, 0.84, 0xFF6F91)] {
    let knobY = bottom + height * level
    color(0xFFFFFF, 0.18).setFill()
    capsule(NSRect(x: x - 22, y: bottom, width: 44, height: height)).fill()
    color(tint).setFill()
    capsule(NSRect(x: x - 22, y: bottom, width: 44, height: knobY - bottom)).fill()

    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -8 * CGFloat(pixels) / 1024),
                      blur: 18 * CGFloat(pixels) / 1024, color: color(0x000000, 0.35).cgColor)
    color(0xFFFFFF).setFill()
    capsule(NSRect(x: x - 70, y: knobY - 42, width: 140, height: 84)).fill()
    context.restoreGState()
    color(tint).setFill()
    capsule(NSRect(x: x - 40, y: knobY - 7, width: 80, height: 14)).fill()
}

try bitmap.representation(using: .png, properties: [:])!
    .write(to: URL(fileURLWithPath: arguments[1]))
