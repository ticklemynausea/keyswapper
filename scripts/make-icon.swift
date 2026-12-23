// Draws the KeySwapper app icon: two keycaps being swapped.
// Usage: swift scripts/make-icon.swift  (writes Assets/AppIcon.icns and Assets/icon.png)

import AppKit

let canvas: CGFloat = 1024

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func drawKeycap(_ rect: NSRect, legend: String) {
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = color(0x0B1240, 0.45)
    shadow.shadowOffset = NSSize(width: 0, height: -14)
    shadow.shadowBlurRadius = 28
    shadow.set()
    color(0xC9CFE6).setFill()
    NSBezierPath(roundedRect: rect, xRadius: 56, yRadius: 56).fill()
    NSGraphicsContext.restoreGraphicsState()

    // Top face, raised towards the back like a real keycap.
    let face = NSRect(x: rect.minX + 26, y: rect.minY + 46, width: rect.width - 52, height: rect.height - 64)
    NSGradient(starting: color(0xFFFFFF), ending: color(0xE8ECF8))!
        .draw(in: NSBezierPath(roundedRect: face, xRadius: 40, yRadius: 40), angle: -90)

    let style = NSMutableParagraphStyle()
    style.alignment = .center
    let attributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 150, weight: .semibold),
        .foregroundColor: color(0x2A2F5C),
        .paragraphStyle: style,
    ]
    let text = NSAttributedString(string: legend, attributes: attributes)
    let height = text.size().height
    text.draw(in: NSRect(x: face.minX, y: face.midY - height / 2, width: face.width, height: height))
}

func drawArrow(from start: NSPoint, to end: NSPoint, c1: NSPoint, c2: NSPoint) {
    let dx = end.x - c2.x, dy = end.y - c2.y
    let length = (dx * dx + dy * dy).squareRoot()
    let d = NSPoint(x: dx / length, y: dy / length)
    let normal = NSPoint(x: -d.y, y: d.x)
    let base = NSPoint(x: end.x - d.x * 40, y: end.y - d.y * 40)

    let path = NSBezierPath()
    path.move(to: start)
    path.curve(to: base, controlPoint1: c1, controlPoint2: c2)
    path.lineWidth = 34
    path.lineCapStyle = .round
    color(0xFFFFFF, 0.95).setStroke()
    path.stroke()

    let head = NSBezierPath()
    head.move(to: NSPoint(x: end.x + d.x * 34, y: end.y + d.y * 34))
    head.line(to: NSPoint(x: base.x + normal.x * 54, y: base.y + normal.y * 54))
    head.line(to: NSPoint(x: base.x - normal.x * 54, y: base.y - normal.y * 54))
    head.close()
    color(0xFFFFFF, 0.95).setFill()
    head.fill()
}

func drawIcon() {
    // macOS icon grid: 824pt body centered on a 1024pt canvas.
    let body = NSRect(x: 100, y: 100, width: 824, height: 824)
    let shape = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)

    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.3)
    shadow.shadowOffset = NSSize(width: 0, height: -10)
    shadow.shadowBlurRadius = 24
    shadow.set()
    color(0x3D3BE0).setFill()
    shape.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGradient(colors: [color(0x6A5CFF), color(0x3D4BE8), color(0x1F8FEF)])!.draw(in: shape, angle: -90)

    drawKeycap(NSRect(x: 168, y: 372, width: 300, height: 300), legend: "⌘")
    drawKeycap(NSRect(x: 556, y: 372, width: 300, height: 300), legend: "⌥")

    drawArrow(from: NSPoint(x: 318, y: 712), to: NSPoint(x: 706, y: 716),
              c1: NSPoint(x: 380, y: 880), c2: NSPoint(x: 650, y: 880))
    drawArrow(from: NSPoint(x: 706, y: 332), to: NSPoint(x: 318, y: 328),
              c1: NSPoint(x: 644, y: 164), c2: NSPoint(x: 374, y: 164))
}

func render(pixels: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = NSSize(width: canvas, height: canvas)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    drawIcon()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let assets = root.appendingPathComponent("Assets")
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

for points in [16, 32, 128, 256, 512] {
    try render(pixels: points).write(to: iconset.appendingPathComponent("icon_\(points)x\(points).png"))
    try render(pixels: points * 2).write(to: iconset.appendingPathComponent("icon_\(points)x\(points)@2x.png"))
}
try render(pixels: 512).write(to: assets.appendingPathComponent("icon.png"))

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", assets.appendingPathComponent("AppIcon.icns").path]
try iconutil.run()
iconutil.waitUntilExit()
print(iconutil.terminationStatus == 0 ? "Wrote Assets/AppIcon.icns and Assets/icon.png" : "iconutil failed")
