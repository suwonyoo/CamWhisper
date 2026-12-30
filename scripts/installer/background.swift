import AppKit

// Finder positions the two icons at (157, 181) and (483, 181), in points from the top.
let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let title = NSImage(contentsOfFile: "branding/title-light.png")!
let canvas = NSSize(width: 640, height: 338)

for scale in [1, 2] {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 640 * scale,
        pixelsHigh: 338 * scale, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
        isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    bitmap.size = canvas
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.current = context
    context.imageInterpolation = .high
    let lilac = NSColor(srgbRed: 0.93, green: 0.91, blue: 1, alpha: 1)
    let ice = NSColor(srgbRed: 0.90, green: 0.98, blue: 0.975, alpha: 1)
    NSGradient(colors: [ice, .white, lilac])!.draw(in: NSRect(origin: .zero, size: canvas), angle: 24)
    title.draw(in: NSRect(x: 214, y: 262, width: 212, height: 42.4))
    let hint = NSAttributedString(string: "Drag CamWhisper to Applications", attributes: [
        .font: NSFont.systemFont(ofSize: 16, weight: .medium),
        .foregroundColor: NSColor(srgbRed: 0.26, green: 0.23, blue: 0.36, alpha: 1)
    ])
    hint.draw(at: NSPoint(x: (canvas.width - hint.size().width) / 2, y: 231))
    let purple = NSColor(srgbRed: 0.44, green: 0.34, blue: 0.70, alpha: 1)
    purple.setStroke()
    let arrow = NSBezierPath()
    arrow.lineWidth = 4
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    arrow.move(to: NSPoint(x: 286, y: 157))
    arrow.line(to: NSPoint(x: 354, y: 157))
    arrow.move(to: NSPoint(x: 340, y: 171))
    arrow.line(to: NSPoint(x: 354, y: 157))
    arrow.line(to: NSPoint(x: 340, y: 143))
    arrow.stroke()

    purple.withAlphaComponent(0.18).setStroke()
    for n in 0..<18 {
        let fan = CGFloat(n) * 2
        let wave = NSBezierPath()
        wave.lineWidth = 0.65
        wave.move(to: NSPoint(x: -2, y: 17 + fan))
        wave.curve(to: NSPoint(x: 642, y: 12 + fan),
                   controlPoint1: NSPoint(x: 220, y: -58 + fan),
                   controlPoint2: NSPoint(x: 417, y: 111 - 2 * fan))
        wave.stroke()
    }
    context.flushGraphics()
    let filename = scale == 1 ? "Install.png" : "Install@2x.png"
    try bitmap.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(filename))
    NSGraphicsContext.current = nil
}
