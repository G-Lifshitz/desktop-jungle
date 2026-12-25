import CoreGraphics
import Foundation

/// What winter, spring and autumn do to a file nobody opens.
enum SeasonPainter {
    private struct Layout {
        let left, right, base: Double, flip: Bool
        init(_ plant: Plant, _ r: inout SeededRandom) {
            left = plant.shape.left; right = plant.shape.right; base = min(65, plant.shape.bottom + 3); flip = r.chance(0.5)
        }
        /// `q` from one side to the other; which side comes first differs per file.
        func x(_ q: Double) -> Double { flip ? right - (right - left) * q : left + (right - left) * q }

        /// Something heaped against the bottom of the icon.
        func pile(_ high: Double, _ phase: Double) -> CGPath {
            shape { p in
                p.move(to: pt(left - 7, base + 2))
                for i in 0...40 {
                    let q = Double(i) / 40
                    p.addLine(to: pt(left - 7 + (right - left + 14) * q, base + 2 - high * pow(sin(q * .pi), 0.55) * (0.75 + 0.25 * sin(q * 8 + phase))))
                }
                p.closeSubpath()
            }
        }
    }

    // MARK: Winter

    /// Frost, then icicles, then it's snowed in among the firs.
    static func winter(_ b: Brush, _ plant: Plant, _ growth: Growth, _ style: ArtStyle) {
        guard growth.dust > 0 else { return }
        var r = SeededRandom(plant.seed ^ 0x1CE)
        let at = Layout(plant, &r), phase = r.next(0, 6), deep = 3 * growth.dust + 6 * growth.moss + 9 * growth.wild
        if style != .pixel { for q in [0.04, 0.96] { frost(b, at.x(q), at.base - 3, 15 * growth.dust, up: true) } }
        if growth.wild > 0 {
            fir(b, at.x(0.04), at.base, 46 * popOut(growth.wild * 1.2), style)
            fir(b, at.x(0.98), at.base, 28 * popOut(growth.wild * 1.2 - 0.15), style)
        }
        if growth.moss > 0 {
            let ice: Shades = (.rgb(240, 250, 255, 0.95), .rgb(176, 216, 244, 0.9), .rgb(120, 176, 222, 0.9))
            for i in 0..<(style == .pixel ? 5 : 8) {
                let x = at.left + 3 + (at.right - at.left - 6) * (Double(i) + r.next(0.1, 0.9)) / (style == .pixel ? 5 : 8), top = plant.shape.edge(x) + 1
                let long = r.next(7, 15) * easeOut(growth.moss) + r.next(0, 9) * growth.wild, w = r.next(1.4, 2.4)
                b.solid(shape { p in p.move(to: pt(x - w, top)); p.addLine(to: pt(x + w, top)); p.addQuadCurve(to: pt(x, top + long), control: pt(x + w * 0.5, top + long * 0.5)); p.addQuadCurve(to: pt(x - w, top), control: pt(x - w * 0.5, top + long * 0.5)) }, ice, style)
            }
        }
        SnowPainter.snow(b, at.pile(deep, phase), top: at.base - deep, bottom: at.base + 2, style)
        if growth.moss > 0 { holly(b, at.x(0.66), at.base - deep * 0.55, 6.5 * popOut(growth.moss * 1.2), style) }
    }

    /// Ice crystals creeping up from a corner.
    private static func frost(_ b: Brush, _ x: Double, _ y: Double, _ s: Double, up: Bool) {
        b.stroke(shape { p in
            for i in 0..<7 {
                let a = -.pi * (0.08 + 0.84 * Double(i) / 6), n = s * (i % 2 == 0 ? 1 : 0.7)
                p.move(to: pt(x, y)); p.addLine(to: pt(x + cos(a) * n, y + sin(a) * n))
                for q in [0.45, 0.7] { for d in [-0.7, 0.7] { p.move(to: pt(x + cos(a) * n * q, y + sin(a) * n * q)); p.addLine(to: pt(x + cos(a) * n * q + cos(a + d) * n * 0.22, y + sin(a) * n * q + sin(a + d) * n * 0.22)) } }
            }
        }, .rgb(255, 255, 255, 0.8), 0.55)
    }

    static func fir(_ b: Brush, _ x: Double, _ y: Double, _ h: Double, _ style: ArtStyle) {
        guard h > 4 else { return }
        b.fill(CGPath(rect: CGRect(x: x - h * 0.04, y: y - h * 0.18, width: h * 0.08, height: h * 0.2), transform: nil), .hex(0x6E4A25))
        for (i, w) in [0.29, 0.23, 0.16].enumerated() {
            let bottom = y - h * (0.13 + 0.25 * Double(i)), top = bottom - h * (i == 2 ? 0.37 : 0.4)
            func side(_ q: Double) -> CGPoint { pt(x + h * w * q, bottom - (bottom - top) * (1 - abs(q))) }
            b.solid(shape { p in
                p.move(to: pt(x, top)); p.addQuadCurve(to: side(1), control: pt(x + h * w * 0.35, bottom - h * 0.12))
                p.addQuadCurve(to: side(-1), control: pt(x, bottom + h * 0.07)); p.addQuadCurve(to: pt(x, top), control: pt(x - h * w * 0.35, bottom - h * 0.12))
            }, (.hex(0x4F9A6E), .hex(0x2A6E4E), .hex(0x174634)), style)
            // Snow on each tier.
            b.fill(shape { p in
                p.move(to: pt(x, top - h * 0.01)); p.addQuadCurve(to: pt(x + h * w * 0.62, bottom - h * 0.1), control: pt(x + h * w * 0.3, bottom - h * 0.16))
                p.addQuadCurve(to: pt(x + h * w * 0.1, bottom - h * 0.13), control: pt(x + h * w * 0.35, bottom - h * 0.06))
                p.addQuadCurve(to: pt(x - h * w * 0.5, bottom - h * 0.11), control: pt(x - h * w * 0.2, bottom - h * 0.07))
                p.addQuadCurve(to: pt(x, top - h * 0.01), control: pt(x - h * w * 0.26, bottom - h * 0.17))
            }, .hex(0xFFFFFF))
        }
    }

    private static func holly(_ b: Brush, _ x: Double, _ y: Double, _ s: Double, _ style: ArtStyle) {
        guard s > 1 else { return }
        for a in [-0.5, Double.pi + 0.5] {
            b.isolated {
                b.ctx.translateBy(x: x, y: y); b.ctx.rotate(by: a)
                b.solid(shape { p in
                    p.move(to: .zero)
                    for d in [-1.0, 1] {
                        let xs = d < 0 ? [0.33, 0.66, 1.0] : [0.66, 0.33, 0]
                        for (i, q) in xs.enumerated() { p.addQuadCurve(to: pt(s * 1.5 * q, q == 1 || q == 0 ? 0 : d * s * 0.5), control: pt(s * 1.5 * (q - d * -0.16), d * s * (i == 1 ? 0.2 : 0.16))) }
                    }
                    p.closeSubpath()
                }, (.hex(0x5FA845), .hex(0x2F8F4E), .hex(0x1F6B45)), style)
            }
        }
        for (dx, dy) in [(-0.28, 0.1), (0.28, 0.12), (0, -0.28)] { b.circle(x + dx * s, y + dy * s, s * 0.3, .hex(0xDC3F36)) }
    }

    /// The file is dealt with: the snow flies off.
    static func flurry(_ b: Brush, _ plant: Plant, _ t: Double, _ style: ArtStyle) {
        var r = SeededRandom(plant.seed ^ 0xF1)
        for i in 0..<34 {
            let a = r.next(-.pi, 0), far = r.next(18, 50), size = r.next(1.4, 4), x = r.next(8, 56), y = r.next(8, 54), q = clamp((t - r.next(0, 0.3)) / 0.66)
            guard q > 0, q < 1 else { continue }
            let e = easeOut(q), cx = x + cos(a) * far * e, cy = y + sin(a) * far * e + 46 * q * q
            b.isolated {
                b.ctx.setAlpha(1 - pow(q, 3))
                if i % 3 == 0, style != .pixel {
                    b.stroke(shape { p in for k in 0..<3 { let a = Double(k) * .pi / 3 + q * 2; p.move(to: pt(cx - cos(a) * size * 1.4, cy - sin(a) * size * 1.4)); p.addLine(to: pt(cx + cos(a) * size * 1.4, cy + sin(a) * size * 1.4)) } }, .hex(0xFFFFFF), 0.9)
                } else { b.circle(cx, cy, size, .hex(i % 2 == 0 ? 0xFFFFFF : 0xE3F1FC)) }
            }
        }
    }

    /// Stands on (0,0), looking left.
    static func penguin(_ b: Brush, _ style: ArtStyle, blink: Bool, flap: Double, step: Double = 0, look: Double = 0) {
        let coat: Shades = (.hex(0x55687E), .hex(0x2B3A4C), .hex(0x16202C))
        for d in [-1.0, 1] {
            b.isolated {
                b.ctx.translateBy(x: d * 7, y: -14); b.ctx.rotate(by: d * (-0.35 - 0.7 * flap))
                b.solid(CGPath(ellipseIn: CGRect(x: -2.2, y: -1, width: 4.4, height: 13), transform: nil), coat, style)
            }
        }
        for d in [-1.0, 1] { b.oval(d * 4 - 1.4, 3.4 - max(0, step * d) * 2.2, 4, 1.6, .hex(0xF08A3C)) }
        b.solid(shape { p in
            p.move(to: pt(-8, 1.6)); p.addCurve(to: pt(0, -30), control1: pt(-12, -10), control2: pt(-9.5, -30))
            p.addCurve(to: pt(8, 1.6), control1: pt(9.5, -30), control2: pt(12, -10)); p.addQuadCurve(to: pt(-8, 1.6), control: pt(0, 4.4)); p.closeSubpath()
        }, coat, style)
        b.oval(-1, -7.6, 6.6, 10, .hex(0xFFFFFF))
        b.ctx.saveGState(); b.ctx.translateBy(x: -look * 0.6, y: -look * 2.2)
        b.oval(-4.2, -21, 3.4, 4.2, .hex(0xFFFFFF)); b.oval(1.8, -21, 3.2, 4.2, .hex(0xFFFFFF))
        for x in [-4.2, 1.4] {
            if blink { b.stroke(shape { p in p.move(to: pt(x - 1.3, -21.4)); p.addLine(to: pt(x + 1.3, -21.4)) }, .hex(0x24160F), 0.8) } else { b.circle(x, -21.4, style == .pixel ? 1.5 : 1.25, .hex(0x24160F)) }
        }
        b.fill(shape { p in p.move(to: pt(-3.4, -18.8)); p.addLine(to: pt(1, -18.8)); p.addLine(to: pt(-2.6 - look * 2.4, -14.6 - look * 2.6)); p.closeSubpath() }, .hex(0xF08A3C))
        b.ctx.restoreGState()
        b.fill(CGPath(roundedRect: CGRect(x: -8, y: -14.6, width: 16, height: 3.2), cornerWidth: 1.6, cornerHeight: 1.6, transform: nil), .hex(0xDC3F36))
        b.fill(CGPath(roundedRect: CGRect(x: 3.2, y: -13.6, width: 3.4, height: 8.5), cornerWidth: 1, cornerHeight: 1, transform: nil), .hex(0xDC3F36))
    }

    // MARK: Spring

    /// Grass comes up, then tulips, then a cherry tree reaches over it.
    static func spring(_ b: Brush, _ plant: Plant, _ growth: Growth, _ style: ArtStyle) {
        guard growth.dust > 0 else { return }
        var r = SeededRandom(plant.seed ^ 0x5B1)
        let at = Layout(plant, &r)
        if growth.wild > 0 { cherry(b, at, plant.shape, easeOut(growth.wild * 1.1), &r, style) }
        let tall = 5 * growth.dust + 6 * growth.moss + 5 * growth.wild, greens: [CGColor] = [.hex(0x8CC84B), .hex(0x5FA845), .hex(0x3F9A50)]
        for i in 0..<(style == .pixel ? 18 : 40) {
            let x = at.left - 5 + (at.right - at.left + 10) * Double(i) / (style == .pixel ? 17 : 39), h = tall * r.next(0.5, 1.15), lean = r.next(-3.5, 3.5)
            b.stroke(shape { p in p.move(to: pt(x, at.base + 2)); p.addQuadCurve(to: pt(x + lean, at.base + 2 - h), control: pt(x, at.base - h * 0.5)) }, r.pick(greens), style == .pixel ? 2 : 1.3)
        }
        guard growth.moss > 0 else { return }
        let colors: [Shades] = [(.hex(0xFF9DB8), .hex(0xF0608A), .hex(0xB83A66)), (.hex(0xFFE68A), .hex(0xFFC933), .hex(0xD9902A)), (.hex(0xD9C2FF), .hex(0xA58BE0), .hex(0x6A4FB0))]
        for (i, q) in [0.2, 0.44, 0.64, 0.86, 0.32].enumerated() where i < 3 || growth.wild > 0.2 {
            tulip(b, at.x(q) + r.next(-2, 2), at.base + 2, r.next(17, 26) * popOut(growth.moss * 1.2) * (i < 3 ? 1 : easeOut(growth.wild)), colors[(i + Int(plant.seed % 3)) % 3], style)
        }
    }

    static func tulip(_ b: Brush, _ x: Double, _ y: Double, _ h: Double, _ c: Shades, _ style: ArtStyle) {
        guard h > 3 else { return }
        let s = clamp(h * 0.17, 1.5, 4.2)
        b.stroke(shape { p in p.move(to: pt(x, y)); p.addLine(to: pt(x, y - h + s)) }, .hex(0x3F9A50), style == .pixel ? 2 : 1.4)
        b.fill(shape { p in p.move(to: pt(x, y)); p.addQuadCurve(to: pt(x + s * 1.7, y - h * 0.55), control: pt(x + s * 1.6, y - h * 0.1)); p.addQuadCurve(to: pt(x, y), control: pt(x + s * 0.3, y - h * 0.35)) }, .hex(0x5FA845))
        let t = y - h
        b.solid(shape { p in
            p.move(to: pt(x - s, t - s * 0.9)); p.addLine(to: pt(x - s * 0.45, t - s * 0.2)); p.addLine(to: pt(x, t - s * 1.15)); p.addLine(to: pt(x + s * 0.45, t - s * 0.2)); p.addLine(to: pt(x + s, t - s * 0.9))
            p.addCurve(to: pt(x - s, t - s * 0.9), control1: pt(x + s * 1.3, t + s * 1.9), control2: pt(x - s * 1.3, t + s * 1.9)); p.closeSubpath()
        }, c, style)
    }

    private static func cherry(_ b: Brush, _ at: Layout, _ icon: IconShape, _ grown: Double, _ r: inout SeededRandom, _ style: ArtStyle) {
        let out: Double = at.flip ? 1 : -1, x = at.x(0), top = icon.edge(at.x(0.3))
        let trunk = [pt(x + out * 3, at.base + 2), pt(x + out * 11, at.base - 26), pt(x + out * 5, top - 14), pt(at.x(0.62), top - 5)]
        let twig = [pt(x + out * 5, at.base - 24), pt(x + out * 8, at.base - 34), pt(x + out * 2, at.base - 36), pt(at.x(0.24), at.base - 26)]
        var buds: [(CGPoint, Double)] = []
        for (path, w, n) in [(trunk, 3.0, 17), (twig, 1.7, 7)] {
            let line = shape { p in for i in 0...20 { p.begin(i == 0, Plant.Vine.bezier(path, Double(i) / 20 * grown)) } }
            b.shadow(style != .pixel, blur: 1.6, drop: 1, alpha: 0.4); b.stroke(line, .hex(0x6E4A35), w); b.shadow(false)
            if style == .botanical { b.isolated { b.ctx.translateBy(x: -0.4, y: -0.4); b.stroke(line, .hex(0xA87A5A, 0.8), w * 0.35) } }
            for i in 0..<n {
                let q = 0.25 + 0.75 * Double(i) / Double(n - 1), c = Plant.Vine.bezier(path, q)
                buds.append((pt(c.x + r.next(-4, 4), c.y + r.next(-4, 4)), clamp((grown - q) * 4 + (grown >= 1 ? 1 : 0))))
            }
        }
        for (i, (p, open)) in buds.enumerated() where open > 0 { BackdropPainter.blossom(b, p.x, p.y, (i % 3 == 0 ? 4.6 : 3.5) * open, i % 4 == 0 ? 1 : 0, style) }
    }

    /// Sits on (0,0), looking left. `nibble` runs -1 to 1.
    static func rabbit(_ b: Brush, _ style: ArtStyle, blink: Bool, nibble: Double, look: Double = 0) {
        b.circle(9, -2, 3.4, .hex(0xFFFFFF))
        b.solid(CGPath(ellipseIn: CGRect(x: -8, y: -15, width: 17, height: 21), transform: nil), fur, style)
        b.oval(-3, -4, 4, 6.5, .hex(0xFFFFFF))
        b.isolated {
            b.ctx.translateBy(x: 0, y: -14); b.ctx.rotate(by: look * 0.34); b.ctx.translateBy(x: 0, y: 14)
            head(b, style, blink: blink, ears: nibble * 0.03)
        }
        // A carrot.
        b.isolated {
            b.ctx.translateBy(x: -8.5, y: -12.4 + nibble * 0.4); b.ctx.rotate(by: 0.5)
            b.stroke(shape { p in for d in [-1.5, 0, 1.5] { p.move(to: pt(5, 0)); p.addLine(to: pt(8.5, d)) } }, .hex(0x3F9A50), 1)
            b.solid(shape { p in p.move(to: pt(-4, 0)); p.addLine(to: pt(5, -1.9)); p.addQuadCurve(to: pt(5, 1.9), control: pt(6.4, 0)); p.closeSubpath() }, (.hex(0xFFB866), .hex(0xF08A3C), .hex(0xB8501F)), style)
        }
        b.stroke(shape { p in p.move(to: pt(-1.5, -10.5)); p.addQuadCurve(to: pt(-6, -10.6), control: pt(-4, -8.6)) }, fur.dark, 2)
    }

    /// Hopping left.
    static func runningRabbit(_ b: Brush, _ style: ArtStyle, gathered: Bool) {
        b.circle(14, -10, 3.4, .hex(0xFFFFFF))
        for (x, dx, w) in gathered ? [(-7.0, 4.0, 2.8), (8, -9, 4)] : [(-8.0, -9.0, 2.8), (9, 10, 4)] {
            b.stroke(shape { p in p.move(to: pt(x, -5)); p.addQuadCurve(to: pt(x + dx, 2.6), control: pt(x + dx * 0.2, 1)) }, fur.dark, w)
        }
        b.solid(shape { p in
            p.move(to: pt(-13, -7)); p.addCurve(to: pt(14, -6), control1: pt(-9, -16), control2: pt(11, gathered ? -23 : -17)); p.addCurve(to: pt(-13, -7), control1: pt(14, 1), control2: pt(-10, 1)); p.closeSubpath()
        }, fur, style)
        b.oval(7, -6, 6, 5.4, fur.main); b.oval(-3, -3.4, 7, 2, .hex(0xFFFFFF))
        b.isolated { b.ctx.translateBy(x: -11, y: 4.5); head(b, style, blink: false, ears: gathered ? 0.5 : 0.95) }
    }

    private static let fur: Shades = (.hex(0xFFFFFF), .hex(0xEFE3D2), .hex(0xC4AE92)), pink = CGColor.hex(0xF8A8C4), ink = CGColor.hex(0x24160F)

    /// `ears` is how far back they lie.
    private static func head(_ b: Brush, _ style: ArtStyle, blink: Bool, ears: Double) {
        for (x, tilt) in [(1.8, 0.24), (-3, -0.06)] {
            b.isolated {
                b.ctx.translateBy(x: x, y: -22); b.ctx.rotate(by: tilt + ears)
                b.solid(CGPath(ellipseIn: CGRect(x: -2.5, y: -15, width: 5, height: 17), transform: nil), fur, style)
                b.oval(-0.3, -6.5, 1.1, 5.4, pink)
            }
        }
        b.solid(CGPath(ellipseIn: CGRect(x: -9.5, y: -25, width: 16, height: 13.5), transform: nil), fur, style)
        if blink { b.stroke(shape { p in p.move(to: pt(-5.4, -19.4)); p.addLine(to: pt(-2.6, -19.4)) }, ink, 0.8) } else {
            b.circle(-4, -19.6, style == .pixel ? 2 : 1.6, ink)
            if style != .pixel { b.circle(-4.6, -20.2, 0.55, .hex(0xFFFFFF)) }
        }
        b.circle(-9, -17.8, 1.1, pink)
    }

    // MARK: Autumn

    /// Leaves pile up, mushrooms follow, and a red creeper climbs over it.
    static func autumn(_ b: Brush, _ plant: Plant, _ growth: Growth, _ style: ArtStyle) {
        guard growth.dust > 0 else { return }
        var r = SeededRandom(plant.seed ^ 0xFA11)
        let at = Layout(plant, &r), phase = r.next(0, 6)
        if growth.wild > 0 {
            PlantPainter.web(b, plant.web, clamp(growth.wild * 1.6), style)
            for v in plant.vines {
                let grown = easeOut((growth.wild * 1.5 - v.delay) / 0.95)
                guard grown > 0 else { continue }
                b.stroke(shape { p in for i in 0...26 { p.begin(i == 0, v.point(Double(i) / 26 * grown)) } }, .hex(0x6B3816), v.width)
                for l in v.leaves {
                    let s = popOut(clamp((grown - l.at) * 5 + (grown >= 1 ? 1 : 0)))
                    if s > 0.05 { BackdropPainter.leaf(b, l.x + cos(l.angle) * l.length / 2, l.y + sin(l.angle) * l.length / 2, l.length * s, l.angle, l.tone < 0.45 ? 2 : l.tone < 0.8 ? 0 : 1, style) }
                }
            }
        }
        if growth.moss > 0 {
            for (q, h, s) in [(0.16, 13.0, 6.5), (0.3, 8, 4.4)] {
                PlantPainter.mushroom(b, Plant.Mushroom(x: at.x(q), height: h, size: s, lean: r.next(-2, 2)), popOut(growth.moss * 1.2), style, base: at.base)
            }
        }
        let deep = 4 * growth.dust + 6 * growth.moss + 6 * growth.wild, heap = at.pile(deep, phase)
        if growth.moss > 0 { b.solid(heap, (.hex(0xB5702F), .hex(0x8A4B22), .hex(0x5E3014)), style) }
        for _ in 0..<Int(5 + 16 * growth.moss + 14 * growth.wild) {
            let q = r.next(), high = deep * pow(sin(q * .pi), 0.55), x = at.left - 6 + (at.right - at.left + 12) * q
            BackdropPainter.leaf(b, x, at.base + 1 - high * r.next(0, 1), r.next(6.5, 10.5), r.next(-0.9, 0.9) + (r.chance(0.5) ? .pi : 0), Int(r.next(0, 4)), style)
        }
        if growth.wild > 0.2 { BackdropPainter.pumpkin(b, at.x(0.8), at.base + 1.5, 8.5 * popOut(growth.wild * 1.2), style) }
    }
}
