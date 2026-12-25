import CoreGraphics
import Foundation

/// The pine forest.
enum ForestPainter {
    private static let litter: [CGColor] = [.hex(0x9A5A2A), .hex(0xC98C4C), .hex(0x6B3816), .hex(0x5FA845)]

    /// Needles and cones come down, then moss, ferns and mushrooms, then the pines close in.
    static func growth(_ b: Brush, _ plant: Plant, _ growth: Growth, _ style: ArtStyle) {
        guard growth.dust > 0 else { return }
        var r = SeededRandom(plant.seed ^ 0xF19E)
        let L = plant.shape.left, R = plant.shape.right, base = min(65, plant.shape.bottom + 3), flip = r.chance(0.5), phase = r.next(0, 6)
        func side(_ q: Double) -> Double { flip ? R - (R - L) * q : L + (R - L) * q }
        if growth.wild > 0 {
            PlantPainter.web(b, plant.web, clamp(growth.wild * 1.6), style)
            pine(b, side(0.2), base + 1, 40 * popOut(growth.wild * 1.2 - 0.2), style, tone: 1)
            pine(b, side(0.0), base + 1, 66 * popOut(growth.wild * 1.2), style)
            pine(b, side(1.0), base + 1, 44 * popOut(growth.wild * 1.2 - 0.1), style)
        }
        if growth.moss > 0 {
            PlantPainter.moss(b, plant, growth.moss * 0.6, style)
            BackdropPainter.fern(b, side(0.76), base + 1, 24 * popOut(growth.moss * 1.2), 5, style)
            for (q, h, s) in [(0.34, 13.0, 6.5), (0.48, 8, 4.4)] {
                PlantPainter.mushroom(b, Plant.Mushroom(x: side(q), height: h, size: s, lean: r.next(-2, 2)), popOut(growth.moss * 1.2), style, base: base)
            }
        }
        let high = 3 * growth.dust + 3 * growth.moss + 3 * growth.wild
        func top(_ q: Double) -> Double { high * pow(sin(q * .pi), 0.55) * (0.75 + 0.25 * sin(q * 8 + phase)) }
        b.solid(shape { p in
            p.move(to: pt(L - 7, base + 2))
            for i in 0...40 { let q = Double(i) / 40; p.addLine(to: pt(L - 7 + (R - L + 14) * q, base + 2 - top(q))) }
            p.closeSubpath()
        }, (.hex(0xB5702F), .hex(0x8A4B22), .hex(0x5E3014)), style)
        for _ in 0..<Int(22 * growth.dust + 20 * growth.moss) {
            let q = r.next(0.03, 0.97)
            needle(b, L - 7 + (R - L + 14) * q, base + 2 - top(q) * r.next(0.3, 1.15), r.next(3, 6), r.next(-0.6, 0.6), r.pick(litter), style)
        }
        cone(b, side(0.6), base - 1.5, 7.5 * growth.dust, 1.2, style)
        if growth.moss > 0 { cone(b, side(0.16), base - 1, 6.5 * popOut(growth.moss), -1.1, style) }
    }

    /// Stands on `y`. Small ones have fewer tiers.
    static func pine(_ b: Brush, _ x: Double, _ y: Double, _ h: Double, _ style: ArtStyle, tone: Int = 0) {
        guard h > 6 else { return }
        let n = h > 90 ? 6 : h > 42 ? 5 : 4
        b.solid(shape { p in
            p.move(to: pt(x - h * 0.035, y)); p.addLine(to: pt(x - h * 0.02, y - h * 0.3)); p.addLine(to: pt(x + h * 0.02, y - h * 0.3)); p.addLine(to: pt(x + h * 0.035, y)); p.closeSubpath()
        }, (.hex(0xA8743C), .hex(0x6E4A25), .hex(0x3E2814)), style)
        for i in 0..<n {
            let q = Double(i) / Double(n), low = y - h * (0.12 + 0.74 * q), high = i == n - 1 ? y - h : low - h * 1.3 / Double(n), half = h * 0.27 * (1 - q * 0.78), teeth = max(4, 10 - i * 2)
            let shades: Shades = tone == 1 ? (.hex(0x3F8066), .hex(0x1F5A45), .hex(0x12382C)) : (.hex(0x5AA06E), .hex(0x2A6E4E), .hex(0x174634))
            // Flat pixels need the tiers told apart by colour.
            let c: Shades = style == .pixel && i % 2 == 1 ? (.hex(0x2F8F4E), .hex(0x2F8F4E), .hex(0x2F8F4E)) : style == .pixel ? (.hex(0x1F6B45), .hex(0x1F6B45), .hex(0x1F6B45)) : shades
            b.solid(shape { p in
                p.move(to: pt(x, high)); p.addQuadCurve(to: pt(x + half, low), control: pt(x + half * 0.3, low - (low - high) * 0.3))
                for j in 1..<teeth {
                    let u = 1 - 2 * Double(j) / Double(teeth)
                    p.addLine(to: pt(x + half * u, low + (1 - u * u) * h * 0.03 - (j % 2 == 1 ? h * 0.028 : 0)))
                }
                p.addLine(to: pt(x - half, low)); p.addQuadCurve(to: pt(x, high), control: pt(x - half * 0.3, low - (low - high) * 0.3))
            }, c, style)
        }
    }

    /// `s` tall, centred on the point.
    static func cone(_ b: Brush, _ x: Double, _ y: Double, _ s: Double, _ angle: Double, _ style: ArtStyle) {
        guard s > 1.5 else { return }
        b.isolated {
            b.ctx.translateBy(x: x, y: y); b.ctx.rotate(by: angle)
            b.solid(shape { p in
                p.move(to: pt(0, -s * 0.52)); p.addCurve(to: pt(0, s * 0.5), control1: pt(s * 0.3, -s * 0.4), control2: pt(s * 0.62, s * 0.44))
                p.addCurve(to: pt(0, -s * 0.52), control1: pt(-s * 0.62, s * 0.44), control2: pt(-s * 0.3, -s * 0.4))
            }, (.hex(0xC98C4C), .hex(0x8A4B22), .hex(0x5E3014)), style)
            guard style != .pixel else { return }
            b.stroke(shape { p in
                for (yy, w) in [(-0.22, 0.17), (0.0, 0.27), (0.22, 0.32)] {
                    p.move(to: pt(-w * s, yy * s - s * 0.05)); p.addQuadCurve(to: pt(0, yy * s - s * 0.05), control: pt(-w * s * 0.5, yy * s + s * 0.12)); p.addQuadCurve(to: pt(w * s, yy * s - s * 0.05), control: pt(w * s * 0.5, yy * s + s * 0.12))
                }
            }, .hex(0xE3B56C), max(0.4, s * 0.06))
        }
    }

    static func needle(_ b: Brush, _ x: Double, _ y: Double, _ n: Double, _ angle: Double, _ color: CGColor, _ style: ArtStyle) {
        b.stroke(shape { p in p.move(to: pt(x - cos(angle) * n / 2, y - sin(angle) * n / 2)); p.addLine(to: pt(x + cos(angle) * n / 2, y + sin(angle) * n / 2)) }, color, style == .pixel ? 1.6 : 0.8)
    }

    /// Needles in a fixed mix of colours.
    static func needles(_ b: Brush, _ x: Double, _ y: Double, _ n: Double, _ r: inout SeededRandom, _ style: ArtStyle) {
        needle(b, x, y, n, r.next(-0.6, 0.6), r.pick(litter), style)
    }

    static func stump(_ b: Brush, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ style: ArtStyle) {
        b.solid(shape { p in
            p.move(to: pt(x - w * 0.66, y)); p.addQuadCurve(to: pt(x - w * 0.46, y - h), control: pt(x - w * 0.46, y - h * 0.3))
            p.addLine(to: pt(x + w * 0.46, y - h)); p.addQuadCurve(to: pt(x + w * 0.68, y), control: pt(x + w * 0.46, y - h * 0.3)); p.closeSubpath()
        }, (.hex(0xA8743C), .hex(0x8A4B22), .hex(0x4A2C16)), style)
        if style != .pixel { b.stroke(shape { p in for q in [-0.28, -0.05, 0.2, 0.36] { p.move(to: pt(x + w * q, y - h * 0.82)); p.addLine(to: pt(x + w * q * 1.15, y - h * 0.2)) } }, .hex(0x4A2C16, 0.6), 1) }
        b.oval(x, y - h, w * 0.47, w * 0.15, .hex(0xEBC07C))
        for q in [0.32, 0.17] { b.ctx.setStrokeColor(.hex(0xC98C4C)); b.ctx.setLineWidth(1); b.ctx.strokeEllipse(in: CGRect(x: x - w * q, y: y - h - w * q * 0.32, width: w * q * 2, height: w * q * 0.64)) }
    }
}
