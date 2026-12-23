import AppKit

/// The menu bar icon: two keycaps with swap arrows, like the app icon.
/// Drawn as a template image so macOS tints it for light and dark menu bars.
enum MenuBarIcon {
    static let image: NSImage = {
        let image = NSImage(size: NSSize(width: 22, height: 18), flipped: false) { _ in
            NSColor.black.set()

            // Keycaps: a solid cap with a cut-out top face, raised towards the back.
            for x in [1.5, 12.5] as [CGFloat] {
                let cap = NSBezierPath(roundedRect: NSRect(x: x, y: 5, width: 8, height: 8), xRadius: 2, yRadius: 2)
                cap.append(NSBezierPath(roundedRect: NSRect(x: x + 1.4, y: 7.6, width: 5.2, height: 4.2), xRadius: 1, yRadius: 1).reversed)
                cap.fill()
            }

            drawArrow(from: NSPoint(x: 5.5, y: 14.2), to: NSPoint(x: 16.3, y: 14.6),
                      c1: NSPoint(x: 6.8, y: 17.6), c2: NSPoint(x: 15.2, y: 17.6))
            drawArrow(from: NSPoint(x: 16.5, y: 3.8), to: NSPoint(x: 5.7, y: 3.4),
                      c1: NSPoint(x: 15.2, y: 0.4), c2: NSPoint(x: 6.8, y: 0.4))
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "KeySwapper"
        return image
    }()

    private static func drawArrow(from start: NSPoint, to end: NSPoint, c1: NSPoint, c2: NSPoint) {
        let dx = end.x - c2.x, dy = end.y - c2.y
        let length = (dx * dx + dy * dy).squareRoot()
        let d = NSPoint(x: dx / length, y: dy / length)
        let normal = NSPoint(x: -d.y, y: d.x)
        let base = NSPoint(x: end.x - d.x * 1.4, y: end.y - d.y * 1.4)

        let path = NSBezierPath()
        path.move(to: start)
        path.curve(to: base, controlPoint1: c1, controlPoint2: c2)
        path.lineWidth = 1.4
        path.lineCapStyle = .round
        path.stroke()

        let head = NSBezierPath()
        head.move(to: NSPoint(x: end.x + d.x * 1.3, y: end.y + d.y * 1.3))
        head.line(to: NSPoint(x: base.x + normal.x * 2.2, y: base.y + normal.y * 2.2))
        head.line(to: NSPoint(x: base.x - normal.x * 2.2, y: base.y - normal.y * 2.2))
        head.close()
        head.fill()
    }
}
