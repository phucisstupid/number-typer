import AppKit

func logo(_ side: CGFloat, inset: CGFloat = 0.03) -> NSImage {
    NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
        let b = rect.insetBy(dx: side*inset, dy: side*inset)
        let r = b.width * 0.235
        let base = NSBezierPath(roundedRect: b, xRadius: r, yRadius: r)
        NSGradient(starting: NSColor(srgbRed: 0.13, green: 0.26, blue: 0.8, alpha: 1),
                   ending: NSColor(srgbRed: 0.25, green: 0.62, blue: 1, alpha: 1))!.draw(in: base, angle: 70)
        func key(_ y: CGFloat, _ color: NSColor) {
            let frame = NSRect(x: b.minX + b.width * 0.155, y: b.minY + b.width*y, width: b.width*0.69, height: b.width*0.615)
            color.setFill()
            NSBezierPath(roundedRect: frame, xRadius: r*0.54, yRadius: r*0.54).fill()
        }
        key(0.137, NSColor(srgbRed: 0.58, green: 0.77, blue: 1, alpha: 1))
        key(0.226, .white)
        let path = NSBezierPath()
        func line(_ x: CGFloat, _ y: CGFloat, _ a: CGFloat, _ c: CGFloat) {
            path.move(to: NSPoint(x:b.minX + b.width*x, y:b.minY + b.width*y))
            path.line(to: NSPoint(x:b.minX + b.width*a, y:b.minY + b.width*c))
        }
        for x: CGFloat in [0.417,0.583] { line(x-0.034,0.364,x+0.034,0.703) }
        for y: CGFloat in [0.46,0.607] { line(0.331,y,0.669,y) }
        path.lineWidth = b.width*0.068
        path.lineCapStyle = .round
        NSColor(srgbRed: 0.17, green: 0.39, blue: 0.90, alpha: 1).setStroke()
        path.stroke()
        return true
    }
}
