import CoreGraphics
import Foundation

enum DesertPainter {
    static let sand = (light: CGColor.hex(0xF7DCA4), main: CGColor.hex(0xEBC07C), dark: CGColor.hex(0xC98C4C))

    /// Sand gathers round the file, then cacti move in.
    static func growth(_ b: Brush, _ plant: Plant, _ growth: Growth, _ style: ArtStyle) {
        var r = SeededRandom(plant.seed ^ 0xDE5E)
        let L = plant.shape.left, R = plant.shape.right, base = min(64, plant.shape.bottom + 3), flip = r.chance(0.5)
        func side(_ q: Double) -> Double { flip ? R - (R - L) * q : L + (R - L) * q }
        if growth.dust > 0 {
            let lines = SnowPainter.outline(plant.shape, seed: plant.seed, amount: 0.45 * growth.dust)
            if let path = SnowPainter.lying(lines) { b.solid(path, sand, style) }
        }
        let tall = r.next(36, 46), small = r.next(13, 18), a = r.next(0.02, 0.1), c = r.next(0.8, 0.95), e = r.next(0.3, 0.6)
        if growth.wild > 0 { cactus(b, side(a), base, tall * popOut(growth.wild * 1.3), style, arms: 2, flower: true) }
        if growth.moss > 0 {
            cactus(b, side(c), base, small * 1.35 * easeOut(growth.moss), style, arms: 1, flower: false)
            barrel(b, side(e), base - 1, 5.5 * easeOut(growth.moss * 1.3), style)
        }
        // The pile in front, so everything stands in it.
        let high = 4 + 5 * growth.dust + 5 * growth.moss + 7 * growth.wild, p1 = r.next(0, 6), p2 = r.next(0, 6)
        b.solid(shape { p in
            p.move(to: pt(L - 7, base + 2))
            for i in 0...40 {
                let q = Double(i) / 40, hump = pow(sin(q * .pi), 0.6)
                let lump = 0.62 + 0.25 * sin(q * 7 + p1) + 0.13 * sin(q * 15 + p2)
                p.addLine(to: pt(L - 7 + (R - L + 14) * q, base + 2 - high * hump * lump))
            }
            p.closeSubpath()
        }, sand, style)
        if growth.wild > 0.3 { skull(b, side(0.62), base - 1.5, 0.8, style) }
    }

    static func cactus(_ b: Brush, _ x: Double, _ y: Double, _ h: Double, _ style: ArtStyle, arms: Int, flower: Bool) {
        guard h > 2 else { return }
        let w = max(3, h * 0.2), green = (light: CGColor.hex(0x8FCB6B), main: CGColor.hex(0x4C9A52), dark: CGColor.hex(0x24623E))
        func column(_ x: Double, _ top: Double, _ bottom: Double, _ w: Double) -> CGPath {
            CGPath(roundedRect: CGRect(x: x - w / 2, y: top, width: w, height: max(bottom - top, w)), cornerWidth: w / 2, cornerHeight: w / 2, transform: nil)
        }
        func ribs(_ x: Double, _ top: Double, _ bottom: Double, _ w: Double) {
            guard style != .pixel, w > 3 else { return }
            b.stroke(shape { p in
                for d in [-0.2, 0.2] { p.move(to: pt(x + d * w, top + w * 0.5)); p.addLine(to: pt(x + d * w, bottom - 1)) }
            }, .rgb(20, 60, 36, 0.35), w * 0.08)
        }
        for i in 0..<arms {
            let d: Double = i == 0 ? 1 : -1, reach = w * 1.25, join = y - h * (i == 0 ? 0.42 : 0.3), top = join - h * (i == 0 ? 0.3 : 0.24), aw = w * 0.72
            b.solid(CGPath(roundedRect: CGRect(x: min(x, x + d * reach) - aw / 2, y: join - aw / 2, width: reach + aw, height: aw), cornerWidth: aw / 2, cornerHeight: aw / 2, transform: nil), green, style)
            b.solid(column(x + d * reach, top, join + aw / 2, aw), green, style)
            ribs(x + d * reach, top, join, aw)
        }
        b.solid(column(x, y - h, y + w / 2, w), green, style)
        ribs(x, y - h, y, w)
        if flower {
            for i in 0..<5 { let a = Double(i) * 1.257; b.circle(x + cos(a) * w * 0.26, y - h + sin(a) * w * 0.2, w * 0.24, .hex(0xF0759C)) }
            b.circle(x, y - h, w * 0.17, .hex(0xFFC933))
        }
    }

    static func barrel(_ b: Brush, _ x: Double, _ y: Double, _ s: Double, _ style: ArtStyle) {
        guard s > 1 else { return }
        b.solid(CGPath(ellipseIn: CGRect(x: x - s, y: y - s * 1.6, width: s * 2, height: s * 1.8), transform: nil),
                (.hex(0xA5D057), .hex(0x5FA845), .hex(0x2C6E3F)), style)
        guard style != .pixel else { return }
        b.stroke(shape { p in
            for d in [-0.55, 0, 0.55] { p.move(to: pt(x + d * s * 0.5, y - s * 1.55)); p.addQuadCurve(to: pt(x + d * s * 0.5, y + s * 0.15), control: pt(x + d * s * 1.8, y - s * 0.7)) }
        }, .rgb(20, 60, 36, 0.4), 0.5)
        b.circle(x, y - s * 1.6, s * 0.3, .hex(0xF08A3C))
    }

    static func skull(_ b: Brush, _ x: Double, _ y: Double, _ s: Double, _ style: ArtStyle) {
        let bone = (light: CGColor.hex(0xFFFFFF), main: CGColor.hex(0xF4EAD2), dark: CGColor.hex(0xC9B997))
        b.isolated {
            b.ctx.translateBy(x: x, y: y); b.ctx.scaleBy(x: s, y: s); b.ctx.rotate(by: -0.2)
            b.stroke(shape { p in
                for d in [-1.0, 1] { p.move(to: pt(d * 4, -9)); p.addQuadCurve(to: pt(d * 11, -14), control: pt(d * 10.5, -8)) }
            }, bone.main, 1.9)
            b.solid(shape { p in
                p.move(to: pt(-5, -10)); p.addQuadCurve(to: pt(5, -10), control: pt(0, -13)); p.addLine(to: pt(2.6, 0))
                p.addQuadCurve(to: pt(-2.6, 0), control: pt(0, 1.6)); p.closeSubpath()
            }, bone, style)
            for d in [-1.0, 1] { b.oval(d * 2.6, -7.2, 1.3, 1.6, .hex(0x24160F)) }
        }
    }

    /// Drawn round (0,0), about 13 in radius.
    static func tumbleweed(_ b: Brush, _ style: ArtStyle) {
        var r = SeededRandom(9)
        for i in 0..<(style == .pixel ? 9 : 22) {
            let a = r.next(0, 2 * .pi), size = r.next(6, 12.5), squash = r.next(0.35, 0.95)
            b.isolated {
                b.ctx.rotate(by: a)
                b.stroke(CGPath(ellipseIn: CGRect(x: -size, y: -size * squash, width: size * 2, height: size * 2 * squash), transform: nil),
                         [CGColor.hex(0x8A4B22), .hex(0xC96F33), .hex(0xD9A04A)][i % 3], style == .pixel ? 1.6 : 0.8)
            }
        }
    }

    /// Stands on (0,0), looking left.
    static func meerkat(_ b: Brush, _ style: ArtStyle, blink: Bool, sway: Double) {
        b.stroke(shape { p in p.move(to: pt(4, 0)); p.addQuadCurve(to: pt(14, -6), control: pt(11, 2)) }, fur.dark, 2)
        b.solid(shape { p in
            p.move(to: pt(-6, 5)); p.addCurve(to: pt(-3.6, -20), control1: pt(-9, -6), control2: pt(-4, -12))
            p.addLine(to: pt(4, -20)); p.addCurve(to: pt(6.5, 5), control1: pt(5, -12), control2: pt(9, -6)); p.closeSubpath()
        }, fur, style)
        b.oval(-1.6, -6, 3.6, 8.5, .hex(0xFFF0DA))
        b.stroke(shape { p in
            p.move(to: pt(-3.4, -15)); p.addQuadCurve(to: pt(-3, -7), control: pt(-6.5, -10)); p.move(to: pt(3.6, -15)); p.addQuadCurve(to: pt(0.8, -7), control: pt(5.5, -10))
        }, fur.dark, 1.9)
        b.isolated { b.ctx.translateBy(x: 0, y: -22); b.ctx.rotate(by: sway); head(b, style, blink: blink) }
    }

    /// On all fours, running left.
    static func runningMeerkat(_ b: Brush, _ style: ArtStyle, gathered: Bool) {
        b.stroke(shape { p in p.move(to: pt(10, -9)); p.addQuadCurve(to: pt(27, -14), control: pt(20, -6)) }, fur.dark, 2)
        for (x, dx, far) in gathered ? [(-8.0, 6.0, true), (9, -6, true), (-7, 3, false), (10, -3, false)] : [(-8.0, -5.0, true), (9, 6, true), (-7, -8, false), (10, 9, false)] {
            b.stroke(shape { p in p.move(to: pt(x, -5)); p.addQuadCurve(to: pt(x + dx, 3.6), control: pt(x + dx * 0.2, 0)) }, far ? fur.dark : fur.main, 2.6)
        }
        b.solid(shape { p in
            p.move(to: pt(-13, -8)); p.addCurve(to: pt(13, -8), control1: pt(-8, -15), control2: pt(8, gathered ? -17 : -13))
            p.addCurve(to: pt(-13, -8), control1: pt(13, 0), control2: pt(-10, 0)); p.closeSubpath()
        }, fur, style)
        b.oval(-1, -3.4, 8.5, 1.8, .hex(0xFFF0DA))
        b.isolated { b.ctx.translateBy(x: -13, y: -12); head(b, style, blink: false) }
    }

    private static let fur = (light: CGColor.hex(0xF3D3A0), main: CGColor.hex(0xD9A866), dark: CGColor.hex(0xA8743C)), ink = CGColor.hex(0x24160F)

    private static func head(_ b: Brush, _ style: ArtStyle, blink: Bool) {
        b.circle(4.8, -2.5, 1.8, ink)
        b.solid(shape { p in
            p.move(to: pt(6, -1)); p.addCurve(to: pt(-2, -7), control1: pt(6, -5.5), control2: pt(2.5, -7.4))
            p.addCurve(to: pt(-10, 1), control1: pt(-6, -6.6), control2: pt(-7, -2)); p.addCurve(to: pt(6, -1), control1: pt(-7, 5), control2: pt(5.5, 5.6)); p.closeSubpath()
        }, fur, style)
        b.oval(-3, -1.6, 2.6, 2.1, .hex(0x6E4A25))
        if blink { b.stroke(shape { p in p.move(to: pt(-4.4, -1.6)); p.addLine(to: pt(-1.8, -1.6)) }, ink, 0.8) } else {
            b.circle(-3.2, -1.7, style == .pixel ? 1.8 : 1.4, ink)
            if style != .pixel { b.circle(-3.7, -2.2, 0.5, .hex(0xFFFFFF)) }
        }
        b.circle(-9.8, 0.8, 1.2, ink)
    }
}
