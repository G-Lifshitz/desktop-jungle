import CoreGraphics
import Foundation

enum ArtStyle: String, CaseIterable {
    case botanical, paper, pixel
    var title: String {
        switch self {
        case .botanical: return "Botanical"
        case .paper: return "Paper Cut"
        case .pixel: return "Pixel"
        }
    }
}

/// How far each layer has grown, 0 to 1. Growth starts at the same ages as
/// `Stage` and creeps on daily after that.
struct Growth {
    let dust, moss, wild: Double
    init(days: Int) {
        let d = Double(days)
        dust = d < 7 ? 0 : clamp((d - 5) / 9)
        moss = d < 30 ? 0 : clamp((d - 25) / 22)
        wild = d < 90 ? 0 : clamp((d - 78) / 34)
    }
    /// Thick enough for a squirrel to live in.
    var hidesSquirrel: Bool { wild > 0.3 }
}

/// Draws the growth for one icon. The result is a square image that extends
/// `padding` art points past the icon on every side.
enum PlantPainter {
    static let padding = 48.0
    static let box = 64 + padding * 2
    static let bloomDuration: TimeInterval = 2.4
    /// Size of one block of pixel art, in art points.
    static let block = 2.0

    enum Moment: Equatable {
        case still
        /// `t` runs 0 to 1.
        case bloom(t: Double, squirrel: Bool)
        case peek(t: Double)
    }

    /// `scale` is pixels per art point.
    static func image(_ plant: Plant, days: Int, style: ArtStyle, scene: Scene = .jungle, scale: Double, moment: Moment = .still) -> CGImage? {
        guard let out = Brush(size: box, origin: padding, scale: scale) else { return nil }
        let growth = Growth(days: days)
        var bloom: Double?
        if case .bloom(let t, _) = moment { bloom = t }
        let fade = bloom.map { 1 - clamp(($0 - 0.52) / 0.3) } ?? 1

        if growth.dust > 0, fade > 0, let grime = grime(plant, growth, style, scene, scale: style == .pixel ? 1 / block : scale) {
            out.isolated {
                out.ctx.setAlpha(fade)
                if style == .pixel { out.ctx.interpolationQuality = .none }
                out.draw(grime, x: 0, y: 0, size: 64)
            }
        }
        guard style == .pixel else {
            paint(out, plant, growth, style, scene, moment, bloom: bloom, fade: fade)
            return out.image
        }
        guard let small = Brush(size: box, origin: padding, scale: 1 / block) else { return nil }
        paint(small, plant, growth, style, scene, moment, bloom: bloom, fade: fade)
        PixelArt.snap(small.ctx, to: scene == .jungle ? PixelArt.palette : PixelArt.wide)
        guard let snapped = small.image else { return nil }
        out.ctx.interpolationQuality = .none
        out.draw(snapped, x: -padding, y: -padding, size: box)
        return out.image
    }

    private static func paint(_ b: Brush, _ plant: Plant, _ growth: Growth, _ style: ArtStyle, _ scene: Scene, _ moment: Moment, bloom: Double?, fade: Double) {
        if case .peek(let t) = moment { Squirrel.peek(b, plant, style, scene, t: t) }
        if fade > 0 {
            b.ctx.setAlpha(fade)
            switch scene {
            case .desert: DesertPainter.growth(b, plant, growth, style)
            case .summer: SummerPainter.growth(b, plant, growth, style)
            case .ocean: OceanPainter.growth(b, plant, growth, style)
            case .snow: SeasonPainter.winter(b, plant, growth, style)
            case .spring: SeasonPainter.spring(b, plant, growth, style)
            case .autumn: SeasonPainter.autumn(b, plant, growth, style)
            case .forest: ForestPainter.growth(b, plant, growth, style)
            case .jungle: greenery(b, plant, growth, style)
            }
            b.ctx.setAlpha(1)
        }
        if let bloom {
            switch scene {
            case .ocean: OceanPainter.burst(b, plant, bloom, style)
            case .snow: SeasonPainter.flurry(b, plant, bloom, style)
            default: flowers(b, plant, bloom, lush: growth.wild > 0.2, style)
            }
        }
        if case .bloom(let t, true) = moment { Squirrel.leap(b, plant, style, scene, t: t) }
    }

    private static func greenery(_ b: Brush, _ plant: Plant, _ growth: Growth, _ style: ArtStyle) {
        fluff(b, plant, growth.dust, style)
        if growth.wild > 0 { web(b, plant.web, clamp(growth.wild * 1.6), style) }
        if growth.moss > 0 { moss(b, plant, growth.moss, style) }
        if growth.wild > 0 {
            let q = popOut((growth.wild - 0.45) / 0.4)
            for m in plant.mushrooms {
                for (d, h, tone) in [(-0.8, 1.5, 2), (0.9, 1.6, 1), (0, 2, 0)] { TropicPainter.monstera(b, m.x + d * 1.5, 65, m.height * h * q, lean: d * 0.8, style, tone: tone) }
            }
            for v in plant.vines { vine(b, v, easeOut((growth.wild * 1.5 - v.delay) / 0.95), style) }
        }
    }

    // MARK: Dust

    /// A see-through film cut to the icon's outline.
    private static func grime(_ plant: Plant, _ growth: Growth, _ style: ArtStyle, _ scene: Scene, scale: Double) -> CGImage? {
        guard let b = Brush(size: 64, scale: scale) else { return nil }
        let dust = growth.dust, all = CGPath(rect: CGRect(x: 0, y: 0, width: 64, height: 64), transform: nil)
        if scene == .ocean {   // a film of algae
            b.fill(all, .rgb(70, 150, 130, 0.42 * dust))
        } else if scene == .snow {   // frost
            b.fill(all, [(0, .rgb(214, 234, 250, 0.5 * dust)), (1, .rgb(236, 247, 255, 0.78 * dust))], from: pt(0, 0), to: pt(0, 64))
        } else if scene == .spring {   // pollen
            b.fill(all, .rgb(232, 218, 120, 0.4 * dust))
        } else if style == .botanical {
            b.fill(all, [(0, .rgb(190, 174, 146, 0.82 * dust)), (0.5, .rgb(150, 136, 112, 0.5 * dust)), (1, .rgb(112, 100, 80, 0.42 * dust))], from: pt(0, 0), to: pt(0, 64))
        } else {
            b.fill(all, .rgb(168, 152, 126, 0.55 * dust))
        }
        for s in plant.specks {
            let a = s.alpha * dust * 0.75
            b.circle(s.x, s.y, style == .pixel ? 1.1 : s.size, s.alpha > 0.5 ? .rgb(238, 228, 208, a) : .rgb(92, 80, 62, a))
        }
        if growth.wild > 0, style == .botanical, scene == .jungle { b.fill(all, .rgb(14, 34, 16, 0.3 * growth.wild)) }
        b.ctx.setBlendMode(.destinationIn)
        b.draw(plant.shape.mask, x: 0, y: 0, size: 64)
        return b.image
    }

    private static func fluff(_ b: Brush, _ plant: Plant, _ dust: Double, _ style: ArtStyle) {
        guard dust > 0 else { return }
        for f in plant.fluff {
            let t = CGAffineTransform(translationX: f.x, y: f.y + 0.3).scaledBy(x: f.w * dust * 0.8, y: f.h * dust * 0.7)
            b.fill(shape { $0.addArc(center: .zero, radius: 1, startAngle: .pi, endAngle: 2 * .pi, clockwise: false, transform: t) },
                   style == .botanical ? .rgb(205, 192, 168, 0.85 * dust) : .hex(0xC9B997))
        }
    }

    // MARK: Moss

    static func moss(_ b: Brush, _ plant: Plant, _ amount: Double, _ style: ArtStyle) {
        let live = plant.moss.map { ($0, easeOut((amount * 1.45 - $0.delay) / 0.55)) }.filter { $0.1 > 0 }
        if style == .botanical {
            for (m, q) in live { b.circle(m.x, m.y + 0.9, m.size * q * 1.12, .hsl(98, 45, 15)) }
            for (m, q) in live {
                b.circle(m.x, m.y, m.size * q, .hsl(82 + m.tone * 26, 48, 25 + m.tone * 9))
                b.stroke(shape { p in   // fuzzy tips
                    for i in 0..<7 {
                        let a = Double.pi * (1.02 + Double(i) / 6 * 0.96) + m.tone, s = m.size * q
                        p.move(to: pt(m.x + cos(a) * s * 0.35, m.y + sin(a) * s * 0.35))
                        p.addLine(to: pt(m.x + cos(a) * s * 1.12, m.y + sin(a) * s * 1.12))
                    }
                }, .hsl(74 + m.tone * 20, 58, 44 + m.tone * 14, 0.9), 0.5)
            }
        } else {
            b.shadow(style == .paper, blur: 1.4, drop: 1, alpha: 0.4)
            for (m, q) in live { b.circle(m.x, m.y, m.size * q * 1.15, .hex(0x2C6E3F)) }
            b.shadow(false)
            for (m, q) in live { b.circle(m.x, m.y - 0.7, m.size * q * 0.85, .hex(0x5FA845)) }
            for (m, q) in live where m.tone > 0.55 { b.circle(m.x - 0.4, m.y - 1.4, m.size * q * 0.42, .hex(0xA5D057)) }
        }
        let q = easeOut(amount * 2 - 1)
        guard q > 0 else { return }
        for s in plant.sprouts {
            let tip = pt(s.x + s.lean * q, s.y - s.height * q)
            b.stroke(shape { p in p.move(to: pt(s.x, s.y)); p.addQuadCurve(to: tip, control: pt(s.x, s.y - s.height * q * 0.6)) },
                     style == .botanical ? .hsl(80, 50, 46) : .hex(0x8CC84B), style == .pixel ? 1.4 : 0.7)
            if style != .pixel { b.oval(tip.x, tip.y, 0.8, 1.3, style == .botanical ? .hsl(38, 60, 52) : .hex(0xE8B04A)) }
        }
    }

    // MARK: Jungle

    static func web(_ b: Brush, _ w: Plant.Web, _ alpha: Double, _ style: ArtStyle) {
        func at(_ i: Int, _ q: Double) -> CGPoint {
            let a = Double.pi / 2 - w.direction * w.rays[i]
            return pt(w.x + cos(a) * w.size * q, w.y + sin(a) * w.size * q)
        }
        let path = shape { p in
            for i in style == .pixel ? [0, 2, 5] : Array(0..<6) { p.move(to: pt(w.x, w.y)); p.addLine(to: at(i, 1)) }
            for q in style == .pixel ? [0.8] : [0.24, 0.42, 0.62, 0.84] {
                for i in 0..<5 {
                    let m = at(i, q * 0.8), n = at(i + 1, q * 0.8)
                    let middle = CGPoint(x: (m.x + n.x) / 2, y: (m.y + n.y) / 2)
                    p.move(to: at(i, q)); p.addQuadCurve(to: at(i + 1, q), control: middle)
                }
            }
        }
        b.stroke(path, .rgb(255, 255, 255, (style == .botanical ? 0.72 : 0.9) * alpha), style == .pixel ? 1 : style == .botanical ? 0.5 : 0.8)
    }

    static func mushroom(_ b: Brush, _ m: Plant.Mushroom, _ grown: Double, _ style: ArtStyle, base: Double = 64) {
        guard grown > 0.02 else { return }
        let s = m.size, h = m.height
        b.isolated {
            b.ctx.translateBy(x: m.x, y: base); b.ctx.scaleBy(x: grown, y: grown)
            b.shadow(style != .pixel, blur: 2, drop: 1, alpha: 0.4)
            b.fill(shape { p in
                p.move(to: pt(-s * 0.3, 1)); p.addQuadCurve(to: pt(-s * 0.22 + m.lean * 0.3, -h), control: pt(-s * 0.12, -h * 0.5))
                p.addLine(to: pt(s * 0.22 + m.lean * 0.3, -h)); p.addQuadCurve(to: pt(s * 0.32, 1), control: pt(s * 0.14, -h * 0.5)); p.closeSubpath()
            }, style == .botanical ? .hex(0xE9DCC0) : .hex(0xF4EAD2))
            b.ctx.translateBy(x: m.lean * 0.3, y: 0)
            let cap = shape { p in
                p.move(to: pt(-s, -h + 1)); p.addCurve(to: pt(s, -h + 1), control1: pt(-s, -h - s * 1.25), control2: pt(s, -h - s * 1.25))
                p.addQuadCurve(to: pt(-s, -h + 1), control: pt(0, -h + 3)); p.closeSubpath()
            }
            b.fill(cap, .hex(0xDC3F36)); b.shadow(false)
            if style == .botanical { b.fill(cap, [(0, .hex(0xF2694B)), (1, .hex(0xA81F1C))], from: pt(-s * 0.4, -h - s * 0.8), to: pt(s * 0.5, -h + 1)) }
            for (x, y, r) in [(-0.45, -0.32, 0.17), (0.12, -0.62, 0.2), (0.55, -0.2, 0.14)] { b.oval(x * s, -h + y * s, r * s, r * s * 0.8, .hex(0xFFF6E6)) }
        }
    }

    private static func vine(_ b: Brush, _ v: Plant.Vine, _ grown: Double, _ style: ArtStyle) {
        guard grown > 0 else { return }
        let stem = shape { p in
            p.move(to: v.point(0))
            for i in 1...26 { p.addLine(to: v.point(Double(i) / 26 * grown)) }
        }
        b.shadow(style != .pixel, blur: 1.8, drop: 1.2, alpha: 0.45)
        b.stroke(stem, style == .botanical ? .hsl(74, 34, 20) : .hex(0x1D5A3A), v.width)
        b.shadow(false)
        if style == .botanical {
            b.isolated { b.ctx.translateBy(x: -0.3, y: -0.35); b.stroke(stem, .hsl(78, 38, 42, 0.8), v.width * 0.35) }
        }
        for l in v.leaves { leaf(b, l, clamp((grown - l.at) * 5 + (grown >= 1 ? 1 : 0)), style) }
    }

    private static func leafShape(_ n: Double, ivy: Bool) -> CGPath {
        shape { p in
            p.move(to: .zero)
            if ivy {
                p.addCurve(to: pt(n * 0.5, -n * 0.28), control1: pt(-n * 0.12, -n * 0.55), control2: pt(n * 0.35, -n * 0.62))
                p.addQuadCurve(to: pt(n, 0), control: pt(n * 0.72, -n * 0.16))
                p.addQuadCurve(to: pt(n * 0.5, n * 0.28), control: pt(n * 0.72, n * 0.16))
                p.addCurve(to: .zero, control1: pt(n * 0.35, n * 0.62), control2: pt(-n * 0.12, n * 0.55))
            } else {
                p.addQuadCurve(to: pt(n, 0), control: pt(n * 0.38, -n * 0.5))
                p.addQuadCurve(to: .zero, control: pt(n * 0.38, n * 0.5))
            }
            p.closeSubpath()
        }
    }

    private static func leaf(_ b: Brush, _ l: Plant.Leaf, _ grown: Double, _ style: ArtStyle) {
        guard grown > 0 else { return }
        let n = l.length
        b.isolated {
            b.ctx.translateBy(x: l.x, y: l.y); b.ctx.rotate(by: l.angle)
            let s = popOut(grown); b.ctx.scaleBy(x: s, y: s)
            if style == .botanical {
                let h = 96 + l.tone * 34, base = 25 + l.tone * 13, path = leafShape(n, ivy: l.ivy)
                b.shadow(true, blur: 2.2, drop: 1.1, alpha: 0.5); b.fill(path, .hsl(h, 50, base)); b.shadow(false)
                b.fill(path, [(0, .hsl(h + 12, 48, base - 9)), (0.55, .hsl(h, 50, base + 3)), (1, .hsl(h - 16, 54, base + 15))], from: .zero, to: pt(n, 0))
                b.isolated {   // light on the upper half
                    b.ctx.addPath(path); b.ctx.clip()
                    b.fill(CGPath(rect: CGRect(x: -n, y: cos(l.angle) >= 0 ? -n : 0, width: n * 2.4, height: n), transform: nil), .hsl(h - 22, 65, 72, 0.22))
                }
                b.stroke(shape { p in
                    p.move(to: pt(0.5, 0)); p.addLine(to: pt(n * 0.88, 0))
                    for q in [0.3, 0.5, 0.68] { for d in [-1.0, 1] { p.move(to: pt(n * q, 0)); p.addLine(to: pt(n * (q + 0.14), d * n * 0.15)) } }
                }, .hsl(h - 25, 50, 70, 0.6), 0.45)
            } else {
                b.shadow(style == .paper, blur: 1.6, drop: 1.3, alpha: 0.42)
                b.fill(leafShape(n * 1.12, ivy: l.ivy), .hex([0x1F6B45, 0x2F8F4E, 0x58AD4A, 0x8CC84B][Int(l.tone * 4)]))
                b.shadow(false)
                if style == .paper {
                    b.fill(shape { p in p.move(to: .zero); p.addQuadCurve(to: pt(n * 1.1, 0), control: pt(n * 0.42, -n * 0.5)); p.closeSubpath() }, .rgb(255, 255, 255, 0.16))
                }
            }
        }
    }

    // MARK: Bloom

    private static func petalColor(_ i: Int, _ style: ArtStyle, lighter: Double = 0) -> CGColor {
        let c: (Double, Double, Double) = style == .botanical
            ? [(338, 78, 74), (44, 95, 64), (268, 62, 76), (12, 84, 68)][i]
            : [(345, 85, 70), (42, 98, 60), (262, 55, 72), (0, 0, 98)][i]
        return .hsl(c.0, c.1, min(96, c.2 + lighter))
    }

    private static func flowers(_ b: Brush, _ plant: Plant, _ t: Double, lush: Bool, _ style: ArtStyle) {
        let leaving = 1 - clamp((t - 0.62) / 0.25)
        if leaving > 0 {
            for f in plant.flowers.suffix(Int(Double(plant.flowers.count) * (lush ? 1 : 0.55))) where t > f.delay {
                b.isolated {
                    b.ctx.setAlpha(leaving)
                    flower(b, f, popOut((t - f.delay) / 0.2) * (0.6 + 0.4 * leaving), style)
                }
            }
        }
        let q = clamp((t - 0.42) / 0.58)
        guard q > 0 else { return }
        for p in plant.petals {
            b.isolated {
                b.ctx.setAlpha(1 - q * q * q)
                b.ctx.translateBy(x: p.x + p.vx * q, y: p.y + p.vy * q + 58 * q * q); b.ctx.rotate(by: p.turn + p.spin * q)
                b.oval(0, 0, p.size, p.size * 0.55, petalColor(p.color, style))
            }
        }
    }

    private static func flower(_ b: Brush, _ f: Plant.Flower, _ s: Double, _ style: ArtStyle) {
        guard s > 0.02 else { return }
        let r = f.size * s
        b.ctx.translateBy(x: f.x, y: f.y); b.ctx.rotate(by: f.turn + (1 - s) * 0.8)
        let petal = CGPath(ellipseIn: CGRect(x: r * 0.05, y: -r * 0.34, width: r, height: r * 0.68), transform: nil)
        for i in 0..<f.petals {
            b.isolated {
                b.ctx.rotate(by: Double(i) / Double(f.petals) * 2 * .pi)
                b.shadow(style != .pixel && i == 0, blur: 2, drop: 1, alpha: 0.35)
                b.fill(petal, petalColor(f.color, style)); b.shadow(false)
                if style == .botanical {
                    b.fill(petal, [(0, petalColor(f.color, style, lighter: -24)), (0.5, petalColor(f.color, style)), (1, petalColor(f.color, style, lighter: 15))], from: .zero, to: pt(r, 0))
                }
            }
        }
        b.circle(0, 0, r * 0.24, f.color == 1 ? .hex(0xA8551C) : .hex(0xFFD34D))
    }
}

/// Turns a small smooth drawing into pixel art: hard edges, a fixed palette and
/// a dark outline.
enum PixelArt {
    static let palette: [(Int, Int, Int)] = [
        0x173D2B, 0x1F6B45, 0x2F8F4E, 0x5FA845, 0x8CC84B, 0xC4E06A, 0xA81F1C, 0xDC3F36, 0xFFF6E6, 0xFFFFFF, 0xF4EAD2, 0xC9B997,
        0xA8987E, 0xF0759C, 0xFFC933, 0xA58BE0, 0x24160F, 0x8A4B22, 0xC96F33, 0xF0A560, 0xD9A04A,
    ].map { ($0 >> 16 & 255, $0 >> 8 & 255, $0 & 255) }

    /// With the sand, coral, snow and water colours too.
    static let wide: [(Int, Int, Int)] = palette + [
        0xEBC07C, 0xC98C4C, 0xF7DCA4, 0xEAD7A4, 0xF08A3C, 0xB8501F, 0xB53E6E, 0x6A4FB0, 0x3FA873, 0x2C8A78, 0x3478D8, 0x7FB8FF,
        0xBEEBFF, 0xE2513B, 0xF8A8C4, 0xE3F1FC, 0xB9D6EE, 0x24303C,
    ].map { ($0 >> 16 & 255, $0 >> 8 & 255, $0 & 255) }

    static func snap(_ ctx: CGContext, to palette: [(Int, Int, Int)] = palette) {
        guard let data = ctx.data else { return }
        let w = ctx.width, h = ctx.height, px = data.assumingMemoryBound(to: UInt8.self)
        var solid = [Bool](repeating: false, count: w * h)
        for i in 0..<w * h {
            let o = i * 4, a = Int(px[o + 3])
            solid[i] = a > 105
            guard solid[i] else { for c in 0..<4 { px[o + c] = 0 }; continue }
            let r = Int(px[o]) * 255 / a, g = Int(px[o + 1]) * 255 / a, b = Int(px[o + 2]) * 255 / a
            func off(_ p: (Int, Int, Int)) -> Int { 2 * (p.0 - r) * (p.0 - r) + 4 * (p.1 - g) * (p.1 - g) + 3 * (p.2 - b) * (p.2 - b) }
            let best = palette.min { off($0) < off($1) }!
            px[o] = UInt8(best.0); px[o + 1] = UInt8(best.1); px[o + 2] = UInt8(best.2); px[o + 3] = 255
        }
        for y in 0..<h {
            for x in 0..<w where !solid[y * w + x] {
                let i = y * w + x
                if (x > 0 && solid[i - 1]) || (x < w - 1 && solid[i + 1]) || (y > 0 && solid[i - w]) || (y < h - 1 && solid[i + w]) {
                    let o = i * 4   // premultiplied
                    px[o] = 17; px[o + 1] = 27; px[o + 2] = 24; px[o + 3] = 215
                }
            }
        }
    }

    /// Pixel art is drawn small, snapped to its palette and enlarged.
    static func draw(width: Double, height: Double, origin: Double, style: ArtStyle, scale: Double, _ body: (Brush) -> Void) -> CGImage? {
        guard let out = Brush(width: width, height: height, origin: origin, scale: scale) else { return nil }
        guard style == .pixel else { body(out); return out.image }
        guard let small = Brush(width: width, height: height, origin: origin, scale: 1 / PlantPainter.block) else { return nil }
        body(small)
        snap(small.ctx, to: wide)
        guard let image = small.image else { return nil }
        out.ctx.interpolationQuality = .none
        out.draw(image, x: -origin, y: -origin, width: Double(image.width) * PlantPainter.block, height: Double(image.height) * PlantPainter.block)
        return out.image
    }
}
