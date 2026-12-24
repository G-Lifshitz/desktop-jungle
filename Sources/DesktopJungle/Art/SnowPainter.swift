import CoreGraphics
import Foundation

/// Draws snow: a cap for each icon, and a snowman.
enum SnowPainter {
    /// Room around an icon for its cap, in art points.
    static let padding = 12.0
    static let box = 64 + padding * 2

    // MARK: Cap

    /// Snow lying on one icon. The picture extends `padding` past it on every side.
    static func cap(_ shape: IconShape, seed: UInt32, style: ArtStyle, scale: Double) -> CGImage? {
        PixelArt.draw(width: box, height: box, origin: padding, style: style, scale: scale) { b in
            let lines = outline(shape, seed: seed)
            guard let body = lying(lines) else { return }
            snow(b, body, top: lines.map(\.top).min()!, bottom: lines.map(\.bottom).max()!, style)
            guard style != .pixel else { return }
            b.isolated {   // shade under the lip
                b.ctx.addPath(body); b.ctx.clip()
                let lip = CGMutablePath()
                lip.move(to: pt(lines[0].x, lines[0].bottom))
                for l in lines { lip.addLine(to: pt(l.x, l.bottom)) }
                b.stroke(lip, .rgb(122, 164, 206, style == .paper ? 0.45 : 0.4), style == .paper ? 2 : 1.6)
            }
        }
    }

    /// Snow settles where the icon is level and slides off where it's steep.
    static func outline(_ shape: IconShape, seed: UInt32, amount: Double = 1) -> [(x: Double, top: Double, bottom: Double)] {
        var r = SeededRandom(seed ^ 0x5F0C)
        let a = r.next(0, 6), b = r.next(0, 6), L = shape.left, R = shape.right
        func smooth(_ x: Double) -> Double { (-2...2).reduce(0) { $0 + shape.edge(x + Double($1)) } / 5 }
        let highest = stride(from: L, through: R, by: 1).map(shape.edge).min() ?? 0
        return stride(from: L - 1.5, through: R + 1.5, by: 0.5).compactMap { x in
            let y = smooth(x), slope = abs(smooth(x + 2) - smooth(x - 2)) / 4
            // Round or pointed icons only get snow near the top.
            guard y < highest + 20 else { return nil }
            let end = clamp(min(x - L + 1.5, R + 1.5 - x, highest + 20 - y) / 7), settle = end.squareRoot() * (1 - 0.6 * clamp(slope))
            let lump = 0.5 + 0.3 * sin(x * 0.21 + a) + 0.2 * sin(x * 0.47 + b)
            let drip = pow(0.5 + 0.5 * sin(x * 0.62 + b * 2), 2) * (0.6 + 0.4 * sin(x * 0.19 + a))
            return (x, y - (3.6 + 3.6 * lump) * settle * amount, y + (1.2 + 3.6 * drip) * settle * amount)
        }
    }

    static func lying(_ lines: [(x: Double, top: Double, bottom: Double)]) -> CGPath? {
        guard lines.count > 3 else { return nil }
        return shape { p in
            for (i, l) in lines.enumerated() { p.begin(i == 0, pt(l.x, l.top)) }
            for l in lines.reversed() { p.addLine(to: pt(l.x, l.bottom)) }
            p.closeSubpath()
        }
    }

    // MARK: Snowman

    /// 64 wide and 76 tall, standing on the bottom edge.
    static func snowman(_ b: Brush, _ style: ArtStyle) {
        func ball(_ y: Double, _ r: Double) { snow(b, CGPath(ellipseIn: CGRect(x: 32 - r, y: y - r, width: r * 2, height: r * 2), transform: nil), top: y - r, bottom: y + r, style) }
        let twig = shape { p in
            p.move(to: pt(22, 42)); p.addLine(to: pt(6, 31)); p.move(to: pt(11, 34.5)); p.addLine(to: pt(9, 27))
            p.move(to: pt(42, 42)); p.addLine(to: pt(58, 34)); p.move(to: pt(53, 36.5)); p.addLine(to: pt(57, 41))
        }
        b.stroke(twig, .hex(0x8A4B22), style == .pixel ? 2 : 1.5)
        ball(61, 17); ball(41, 12.5); ball(24, 9.5)
        let coal = CGColor.hex(0x24303C)
        for (x, y) in [(28.5, 22.0), (35.5, 22), (32, 41), (32, 47)] {
            if style == .pixel {   // one whole block each
                b.fill(CGPath(rect: CGRect(x: (x / 2).rounded(.down) * 2, y: (y / 2).rounded(.down) * 2, width: 2, height: 2), transform: nil), coal)
            } else { b.circle(x, y, 1.1, coal) }
        }
        // Scarf, then nose over it.
        let scarf = shape { p in
            p.addRoundedRect(in: CGRect(x: 23, y: 30, width: 18, height: 4.6), cornerWidth: 2.2, cornerHeight: 2.2)
            p.addRoundedRect(in: CGRect(x: 36, y: 31.5, width: 4.6, height: 13), cornerWidth: 1.4, cornerHeight: 1.4)
        }
        b.fill(scarf, .hex(0xDC3F36))
        if style != .pixel { b.fill(CGPath(rect: CGRect(x: 36, y: 40.5, width: 4.6, height: 1.6), transform: nil), .hex(0xFFF6E6)) }
        b.fill(shape { p in p.move(to: pt(32, 23.6)); p.addLine(to: pt(43, 26.4)); p.addLine(to: pt(32, 27)); p.closeSubpath() }, .hex(0xF08A3C))
        // Hat
        b.fill(CGPath(roundedRect: CGRect(x: 21.5, y: 14, width: 21, height: 3), cornerWidth: 1.5, cornerHeight: 1.5, transform: nil), coal)
        b.fill(CGPath(rect: CGRect(x: 26, y: 3, width: 12, height: 12), transform: nil), coal)
        b.fill(CGPath(rect: CGRect(x: 26, y: 10, width: 12, height: 2), transform: nil), .hex(0xDC3F36))
    }

    // MARK: Shared

    static func snow(_ b: Brush, _ path: CGPath, top: Double, bottom: Double, _ style: ArtStyle) {
        b.shadow(style != .pixel, blur: 2, drop: 1, alpha: 0.35)
        b.fill(path, .rgb(255, 255, 255))
        b.shadow(false)
        switch style {
        case .botanical: b.fill(path, [(0, .rgb(255, 255, 255)), (0.45, .hex(0xF4F9FE)), (1, .hex(0xC3DAF0))], from: pt(0, top), to: pt(0, bottom))
        case .paper: b.fill(path, .hex(0xFAFDFF))
        case .pixel: b.fill(path, [(0, .rgb(255, 255, 255)), (0.6, .rgb(255, 255, 255)), (1, .hex(0xC9E0F3))], from: pt(0, top), to: pt(0, bottom))
        }
    }
}
