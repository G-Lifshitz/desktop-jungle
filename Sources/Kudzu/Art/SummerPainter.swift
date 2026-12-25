import CoreGraphics
import Foundation

enum SummerPainter {
    private static let sand = DesertPainter.sand

    /// Sand and shells wash up, then a sandcastle, then someone moves in under a palm.
    static func growth(_ b: Brush, _ plant: Plant, _ growth: Growth, _ style: ArtStyle) {
        var r = SeededRandom(plant.seed ^ 0x5EA)
        let L = plant.shape.left, R = plant.shape.right, base = min(64, plant.shape.bottom + 3), flip = r.chance(0.5), phase = r.next(0, 6)
        func side(_ q: Double) -> Double { flip ? R - (R - L) * q : L + (R - L) * q }
        if growth.wild > 0 { palm(b, side(0.02), base + 1, 58 * popOut(growth.wild * 1.2), lean: flip ? -1 : 1, style) }
        let high = 4 + 3 * growth.dust + 4 * growth.moss + 4 * growth.wild
        if growth.moss > 0 { castle(b, side(0.74), base - high * 0.45, 17 * popOut(growth.moss * 1.2) + 5 * growth.wild, style) }
        b.solid(shape { p in
            p.move(to: pt(L - 7, base + 2))
            for i in 0...40 { let q = Double(i) / 40; p.addLine(to: pt(L - 7 + (R - L + 14) * q, base + 2 - high * pow(sin(q * .pi), 0.6) * (0.75 + 0.25 * sin(q * 8 + phase)))) }
            p.closeSubpath()
        }, sand, style)
        shell(b, side(0.3), base - 0.5, 3.4, style)
        if growth.dust > 0 { OceanPainter.starfish(b, side(0.48), base - 1, 4.6 * growth.dust, style) }
    }

    /// Leans towards `lean`, 1 being right.
    static func palm(_ b: Brush, _ x: Double, _ y: Double, _ h: Double, lean: Double, _ style: ArtStyle) {
        guard h > 6 else { return }
        let top = pt(x + lean * h * 0.2, y - h * 0.82), bend = pt(x - lean * h * 0.08, y - h * 0.45), w = h * 0.075
        func at(_ t: Double) -> CGPoint { let u = 1 - t; return pt(u * u * x + 2 * u * t * bend.x + t * t * top.x, u * u * y + 2 * u * t * bend.y + t * t * top.y) }
        b.shadow(style != .pixel, blur: 1.6, drop: 1, alpha: 0.35)
        b.stroke(shape { p in for i in 0...14 { p.begin(i == 0, at(Double(i) / 14)) } }, .hex(0xA8743C), w); b.shadow(false)
        if style != .pixel { for i in 1..<9 { let c = at(Double(i) / 9); b.stroke(shape { p in p.move(to: pt(c.x - w * 0.4, c.y)); p.addLine(to: pt(c.x + w * 0.4, c.y - w * 0.1)) }, .hex(0x6E4A25, 0.7), w * 0.16) } }
        for (i, a) in [-2.95, -0.2, -2.45, -0.7, -1.95, -1.2].enumerated() {
            let n = h * (i < 2 ? 0.4 : 0.44), tip = pt(top.x + cos(a) * n, top.y + sin(a) * n * 0.55 + n * 0.32), mid = pt(top.x + cos(a) * n * 0.6, top.y + sin(a) * n * 0.75 - n * 0.12)
            b.solid(shape { p in
                p.move(to: top); p.addQuadCurve(to: tip, control: pt(mid.x, mid.y - n * 0.15)); p.addQuadCurve(to: top, control: pt(mid.x, mid.y + n * 0.2))
            }, i % 2 == 0 ? (.hex(0x5FA845), .hex(0x2F8F4E), .hex(0x1F6B45)) : (.hex(0x8CC84B), .hex(0x5FA845), .hex(0x2F8F4E)), style)
        }
        for d in [-0.5, 0.6] { b.circle(top.x + d * w, top.y + w * 0.7, w * 0.6, .hex(0x6E4A25)) }
    }

    static func castle(_ b: Brush, _ x: Double, _ y: Double, _ s: Double, _ style: ArtStyle) {
        guard s > 4 else { return }
        let wall: Shades = (.hex(0xF7DCA4), .hex(0xE3B56C), .hex(0xBD8446))
        func tower(_ cx: Double, _ w: Double, _ h: Double) {
            b.solid(shape { p in
                p.move(to: pt(cx - w * 0.56, y + 3)); p.addLine(to: pt(cx - w * 0.5, y - h))
                for i in 0..<5 {   // battlements
                    let a = cx - w * 0.5 + w * Double(i) / 5, up = i % 2 == 0 ? w * 0.22 : 0
                    p.addLine(to: pt(a, y - h - up)); p.addLine(to: pt(a + w / 5, y - h - up))
                }
                p.addLine(to: pt(cx + w * 0.5, y - h)); p.addLine(to: pt(cx + w * 0.56, y + 3)); p.closeSubpath()
            }, wall, style)
        }
        tower(x - s * 0.5, s * 0.45, s * 0.6); tower(x + s * 0.5, s * 0.45, s * 0.6); tower(x, s * 0.72, s * 0.85)
        b.fill(shape { p in p.addArc(center: pt(x, y - s * 0.18), radius: s * 0.14, startAngle: .pi, endAngle: 0, clockwise: false); p.addLine(to: pt(x + s * 0.14, y + 3)); p.addLine(to: pt(x - s * 0.14, y + 3)); p.closeSubpath() }, .hex(0x8A5A2C))
        b.stroke(shape { p in p.move(to: pt(x, y - s * 0.9)); p.addLine(to: pt(x, y - s * 1.5)) }, .hex(0x6E4A25), max(0.7, s * 0.05))
        b.fill(shape { p in p.move(to: pt(x, y - s * 1.5)); p.addLine(to: pt(x + s * 0.42, y - s * 1.33)); p.addLine(to: pt(x, y - s * 1.16)); p.closeSubpath() }, .hex(0xDC3F36))
    }

    static func shell(_ b: Brush, _ x: Double, _ y: Double, _ s: Double, _ style: ArtStyle) {
        b.solid(shape { p in p.move(to: pt(x, y + s * 0.5)); p.addLine(to: pt(x - s, y - s * 0.3)); p.addQuadCurve(to: pt(x + s, y - s * 0.3), control: pt(x, y - s * 1.7)); p.closeSubpath() },
                (.hex(0xFFE3EA), .hex(0xF8A8C4), .hex(0xC96F8E)), style)
        if style != .pixel { b.stroke(shape { p in for d in [-0.5, 0, 0.5] { p.move(to: pt(x, y + s * 0.4)); p.addLine(to: pt(x + d * s, y - s * 0.75)) } }, .hex(0xC96F8E, 0.7), s * 0.09) }
    }

    /// Stands on (x, y).
    static func parasol(_ b: Brush, _ x: Double, _ y: Double, _ h: Double, _ style: ArtStyle) {
        b.isolated {
            b.ctx.translateBy(x: x, y: y); b.ctx.rotate(by: 0.16)
            b.stroke(shape { p in p.move(to: .zero); p.addLine(to: pt(0, -h)) }, .hex(0xF4EAD2), h * 0.04)
            let w = h * 0.55, top = -h * 0.98, rim = -h * 0.62
            func edge(_ q: Double) -> CGPoint { pt(w * q, rim) }
            b.shadow(style != .pixel, blur: 2, drop: 1, alpha: 0.35)
            for i in 0..<6 {
                let a = Double(i) / 3 - 1, z = Double(i + 1) / 3 - 1
                b.fill(shape { p in
                    p.move(to: pt(0, top)); p.addQuadCurve(to: edge(a), control: pt(w * a * 0.85, top + h * 0.05))
                    p.addQuadCurve(to: edge(z), control: pt(w * (a + z) / 2, rim + h * 0.05)); p.addQuadCurve(to: pt(0, top), control: pt(w * z * 0.85, top + h * 0.05))
                }, i % 2 == 0 ? .hex(0xDC3F36) : .hex(0xFFF6E6))
            }
            b.shadow(false); b.circle(0, top, h * 0.03, .hex(0xFFC933))
        }
    }

    /// Drawn round (0,0), about 13 in radius.
    static func beachBall(_ b: Brush, _ style: ArtStyle) {
        let ball = CGPath(ellipseIn: CGRect(x: -13, y: -13, width: 26, height: 26), transform: nil)
        b.fill(ball, .hex(0xFFFFFF))
        for (i, c) in [CGColor.hex(0xDC3F36), .hex(0x3478D8), .hex(0xFFC933)].enumerated() {
            let a = Double(i) * 2 * .pi / 3
            b.fill(shape { p in p.move(to: .zero); p.addArc(center: .zero, radius: 13, startAngle: a, endAngle: a + .pi / 3, clockwise: false); p.closeSubpath() }, c)
        }
        b.circle(0, 0, 2.6, .hex(0xFFFFFF))
        if style != .pixel { b.stroke(ball, .rgb(20, 40, 70, 0.25), 0.8) }
    }
}
