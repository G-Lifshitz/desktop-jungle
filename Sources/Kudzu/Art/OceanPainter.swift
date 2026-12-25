import CoreGraphics
import Foundation

enum OceanPainter {
    static let sand = (light: CGColor.hex(0xFBF0CE), main: CGColor.hex(0xEAD7A4), dark: CGColor.hex(0xC2A56C))
    private static let corals: [Shades] = [
        (.hex(0xFFB3C4), .hex(0xF0759C), .hex(0xB53E6E)), (.hex(0xFFC489), .hex(0xF08A3C), .hex(0xB8501F)), (.hex(0xD9C2FF), .hex(0xA58BE0), .hex(0x6A4FB0)),
    ]

    /// A reef builds up: weed, then coral, until the file is a home for crabs.
    static func growth(_ b: Brush, _ plant: Plant, _ growth: Growth, _ style: ArtStyle) {
        var r = SeededRandom(plant.seed ^ 0x0CEA)
        let L = plant.shape.left, R = plant.shape.right, base = min(65, plant.shape.bottom + 3), flip = r.chance(0.5)
        func side(_ q: Double) -> Double { flip ? R - (R - L) * q : L + (R - L) * q }
        let first = Int(r.next(0, 3)), seeds = (0..<6).map { _ in UInt32(r.next(1, 60000)) }
        weed(b, side(0.06), base + 1, 13 + 12 * growth.dust + 16 * growth.moss + 10 * growth.wild, style, seed: seeds[0])
        if growth.dust > 0 { weed(b, side(0.93), base + 1, 24 * growth.dust + 14 * growth.wild, style, seed: seeds[1]) }
        if growth.moss > 0 {
            let q = easeOut(growth.moss * 1.2), top = side(0.24)
            branch(b, top, plant.shape.edge(top) + 2, 13 * q + 7 * growth.wild, corals[first], style, seed: seeds[2])
            tubes(b, side(0.84), base, 15 * q + 8 * growth.wild, corals[(first + 1) % 3], style)
            brain(b, side(0.2), base, 6 * q + 3 * growth.wild, corals[(first + 2) % 3], style)
        }
        if growth.wild > 0 {
            let q = easeOut(growth.wild), right = side(0.8)
            tubes(b, right, plant.shape.edge(right) + 2, 12 * q, corals[(first + 2) % 3], style)
            branch(b, side(0.02), base + 1, 32 * q, corals[(first + 1) % 3], style, seed: seeds[3])
            starfish(b, side(0.56), base * 0.55, 7 * q, style)
        }
        let high = 3 + 3 * growth.dust + 4 * growth.moss, phase = r.next(0, 6)
        b.solid(shape { p in
            p.move(to: pt(L - 7, base + 2))
            for i in 0...36 { let q = Double(i) / 36; p.addLine(to: pt(L - 7 + (R - L + 14) * q, base + 2 - high * pow(sin(q * .pi), 0.6) * (0.75 + 0.25 * sin(q * 9 + phase)))) }
            p.closeSubpath()
        }, sand, style)
    }

    /// The file is dealt with: bubbles instead of flowers.
    static func burst(_ b: Brush, _ plant: Plant, _ t: Double, _ style: ArtStyle) {
        for f in plant.flowers + plant.flowers {
            let q = clamp((t - f.delay) / 0.62)
            guard q > 0, q < 1 else { continue }
            bubble(b, f.x + sin(q * 9 + f.turn) * 4, f.y + 8 - 74 * q, f.size * (0.5 + 0.5 * popOut(q * 3)), style, alpha: 1 - pow(q, 4))
        }
        for p in plant.petals {
            let q = clamp((t - 0.12) / 0.75)
            guard q > 0, q < 1 else { continue }
            bubble(b, p.x + p.vx * 0.6 * q, p.y + 12 - (60 - p.vy) * q, p.size, style, alpha: 1 - pow(q, 3))
        }
    }

    static func bubble(_ b: Brush, _ x: Double, _ y: Double, _ r: Double, _ style: ArtStyle, alpha: Double = 1) {
        b.circle(x, y, r, .rgb(190, 235, 255, (style == .pixel ? 1 : 0.35) * alpha))
        b.stroke(CGPath(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2), transform: nil), .rgb(255, 255, 255, 0.85 * alpha), max(0.5, r * 0.14))
        b.oval(x - r * 0.35, y - r * 0.4, r * 0.24, r * 0.2, .rgb(255, 255, 255, alpha))
    }

    static func weed(_ b: Brush, _ x: Double, _ y: Double, _ h: Double, _ style: ArtStyle, seed: UInt32) {
        var r = SeededRandom(seed)
        for i in 0..<3 {
            let height = h * r.next(0.6, 1), x = x + (Double(i) - 1) * 3.2, phase = r.next(0, 6), w = clamp(h * 0.09, 1.4, 4)
            func at(_ q: Double) -> CGPoint { pt(x + sin(q * 5 + phase) * (1 + h * 0.06) * q, y - height * q) }
            b.solid(shape { p in
                let n = 18
                for k in 0...n { let q = Double(k) / Double(n), c = at(q); p.begin(k == 0, pt(c.x - w * (1 - q * 0.85) * (0.75 + 0.25 * sin(q * 22)), c.y)) }
                for k in stride(from: n, through: 0, by: -1) { let q = Double(k) / Double(n), c = at(q); p.addLine(to: pt(c.x + w * (1 - q * 0.85) * (0.75 + 0.25 * cos(q * 22)), c.y)) }
                p.closeSubpath()
            }, [(.hex(0x8FD6A0), .hex(0x3FA873), .hex(0x1C6B54)), (.hex(0xB7DC7A), .hex(0x74B04A), .hex(0x3A7038)), (.hex(0x6CC7A8), .hex(0x2C8A78), .hex(0x145250))][i], style)
        }
    }

    static func branch(_ b: Brush, _ x: Double, _ y: Double, _ h: Double, _ c: Shades, _ style: ArtStyle, seed: UInt32) {
        guard h > 3 else { return }
        var r = SeededRandom(seed)
        var limbs: [(CGPoint, CGPoint, Double)] = []
        func grow(_ from: CGPoint, _ angle: Double, _ length: Double, _ width: Double, _ depth: Int) {
            let to = pt(from.x + cos(angle) * length, from.y + sin(angle) * length)
            limbs.append((from, to, width))
            guard depth > 0 else { return }
            for d in [-1.0, 1] { grow(to, angle + d * r.next(0.3, 0.62), length * r.next(0.66, 0.85), width * 0.78, depth - 1) }
        }
        grow(pt(x, y), -.pi / 2 + r.next(-0.15, 0.15), h * 0.36, max(1.6, h * 0.13), style == .pixel ? 2 : 3)
        for (shift, color, thin) in [(0.5, c.dark, 1.0), (0, c.main, 0.92), (-0.3, c.light, 0.3)] where style != .pixel || shift == 0 {
            b.shadow(shift == 0.5, blur: 1.8, drop: 1, alpha: 0.35)
            b.ctx.beginTransparencyLayer(auxiliaryInfo: nil)
            for (p, q, w) in limbs { b.stroke(shape { $0.move(to: pt(p.x + shift, p.y + shift)); $0.addLine(to: pt(q.x + shift, q.y + shift)) }, color, w * thin) }
            b.ctx.endTransparencyLayer(); b.shadow(false)
        }
    }

    static func tubes(_ b: Brush, _ x: Double, _ y: Double, _ h: Double, _ c: Shades, _ style: ArtStyle) {
        guard h > 3 else { return }
        for (d, q) in [(-0.3, 0.72), (0.34, 0.6), (0.02, 1.0)] {
            let w = h * 0.3, cx = x + d * h, top = y - h * q
            b.solid(shape { p in
                p.move(to: pt(cx - w * 0.36, y + 1)); p.addLine(to: pt(cx - w / 2, top)); p.addLine(to: pt(cx + w / 2, top)); p.addLine(to: pt(cx + w * 0.36, y + 1)); p.closeSubpath()
            }, c, style)
            b.oval(cx, top, w / 2, w * 0.24, c.light); b.oval(cx, top, w * 0.32, w * 0.14, c.dark)
        }
    }

    static func brain(_ b: Brush, _ x: Double, _ y: Double, _ s: Double, _ c: Shades, _ style: ArtStyle) {
        guard s > 1.5 else { return }
        b.solid(shape { p in p.addArc(center: pt(x, y), radius: s, startAngle: .pi, endAngle: 0, clockwise: false); p.closeSubpath() }, c, style)
        guard style != .pixel else { return }
        b.stroke(shape { p in
            for q in [0.35, 0.65] { p.addArc(center: pt(x, y), radius: s * q, startAngle: .pi * 1.08, endAngle: -.pi * 0.08, clockwise: false); p.closeSubpath() }
        }, c.dark.copy(alpha: 0.5)!, s * 0.08)
    }

    static func starfish(_ b: Brush, _ x: Double, _ y: Double, _ s: Double, _ style: ArtStyle) {
        guard s > 1.5 else { return }
        b.solid(shape { p in
            for i in 0..<10 {
                let a = Double(i) * .pi / 5 - 1.3, q = i % 2 == 0 ? s : s * 0.45
                p.begin(i == 0, pt(x + cos(a) * q, y + sin(a) * q))
            }
            p.closeSubpath()
        }, (.hex(0xFFD08A), .hex(0xF0913C), .hex(0xBF5B22)), style)
        guard style != .pixel else { return }
        for i in 0..<5 { let a = Double(i) * .pi * 0.4 - 1.3; for q in [0.25, 0.5] { b.circle(x + cos(a) * s * q, y + sin(a) * s * q, s * 0.06, .hex(0xFFF0DA)) } }
    }

    enum Fish: CaseIterable { case clown, tang, gold }

    /// Centred on (0,0), swimming left, about 30 long.
    static func fish(_ b: Brush, _ kind: Fish, _ style: ArtStyle) {
        let c: Shades = [.clown: (.hex(0xFFB066), .hex(0xF07A2C), .hex(0xC04E16)), .tang: (.hex(0x7FB8FF), .hex(0x3478D8), .hex(0x1B438F)), .gold: (.hex(0xFFE68A), .hex(0xFFC933), .hex(0xD9902A))][kind]!
        let tail = kind == .tang ? (CGColor.hex(0xFFE68A), CGColor.hex(0xFFC933), CGColor.hex(0xD9902A)) : c
        b.solid(shape { p in p.move(to: pt(8, 0)); p.addQuadCurve(to: pt(17, -8), control: pt(12, -3)); p.addQuadCurve(to: pt(17, 8), control: pt(13.5, 0)); p.addQuadCurve(to: pt(8, 0), control: pt(12, 3)); p.closeSubpath() }, tail, style)
        b.solid(shape { p in p.move(to: pt(-5, -5)); p.addQuadCurve(to: pt(7, -4), control: pt(3, -14)); p.closeSubpath(); p.move(to: pt(-2, 6)); p.addQuadCurve(to: pt(6, 4), control: pt(4, 12)); p.closeSubpath() }, c, style)
        let body = shape { p in p.move(to: pt(-14, 0.5)); p.addCurve(to: pt(11, 0), control1: pt(-8, -11), control2: pt(5, -8)); p.addCurve(to: pt(-14, 0.5), control1: pt(5, 8), control2: pt(-8, 11)); p.closeSubpath() }
        b.solid(body, c, style)
        b.isolated {
            b.ctx.addPath(body); b.ctx.clip()
            switch kind {
            case .clown: for x in [-5.0, 3.6] { b.fill(CGPath(rect: CGRect(x: x - 0.6, y: -12, width: 4.2, height: 24), transform: nil), .hex(0x24160F)); b.fill(CGPath(rect: CGRect(x: x, y: -12, width: 3, height: 24), transform: nil), .hex(0xFFFFFF)) }
            case .tang: b.stroke(shape { p in p.move(to: pt(-6, -5)); p.addQuadCurve(to: pt(11, 1), control: pt(3, -6)) }, .hex(0x14264F), 2.6)
            case .gold: b.fill(CGPath(rect: CGRect(x: -20, y: 2, width: 40, height: 12), transform: nil), .rgb(255, 246, 230, 0.5))
            }
        }
        b.circle(-9.2, -1.4, style == .pixel ? 2 : 1.9, .hex(0xFFFFFF)); b.circle(-9.6, -1.4, style == .pixel ? 1.2 : 1.1, .hex(0x24160F))
        b.stroke(shape { p in p.move(to: pt(-2, 2)); p.addQuadCurve(to: pt(2.6, 3.4), control: pt(1.5, 0.6)) }, c.dark, 1)
    }

    /// Stands on (0,0). `snap` opens the claws, 0 to 1. `step` is -1 or 1 on the move.
    static func crab(_ b: Brush, _ style: ArtStyle, blink: Bool, snap: Double, step: Double = 0, look: Double = 0) {
        let c: Shades = (.hex(0xFF9A7A), .hex(0xE2513B), .hex(0x9E2A22)), ink = CGColor.hex(0x24160F)
        b.stroke(shape { p in
            for d in [-1.0, 1] { for (i, r) in [(0.0, 12.0), (1, 14.5), (2, 12)] { 
                let s = step * d * (i == 1 ? -1 : 1)   // every other leg is in the air
                p.move(to: pt(d * 6, -6 + i)); p.addQuadCurve(to: pt(d * r + s * 1.6, 2 + i - max(0, s) * 2.6), control: pt(d * (r + 1), -7 + i * 2))
            } }
            for d in [-1.0, 1] { p.move(to: pt(d * 7, -8)); p.addQuadCurve(to: pt(d * 13, -15), control: pt(d * 14, -8)) }
            for d in [-1.0, 1] { p.move(to: pt(d * 3, -11)); p.addLine(to: pt(d * 3.6, -17)) }
        }, c.dark, 1.7)
        for d in [-1.0, 1] {
            b.isolated {
                b.ctx.translateBy(x: d * 13, y: -16); b.ctx.scaleBy(x: d, y: 1); b.ctx.rotate(by: -0.2)
                let open = 0.35 + 0.5 * snap
                b.solid(shape { p in
                    p.move(to: .zero); p.addArc(center: .zero, radius: 5, startAngle: -.pi / 2 + open / 2, endAngle: -.pi / 2 - open / 2 + 2 * .pi, clockwise: false); p.closeSubpath()
                }, c, style)
            }
        }
        b.solid(shape { p in
            p.move(to: pt(-10, -8)); p.addCurve(to: pt(10, -8), control1: pt(-8, -15), control2: pt(8, -15)); p.addCurve(to: pt(-10, -8), control1: pt(9, 3), control2: pt(-9, 3)); p.closeSubpath()
        }, c, style)
        for d in [-1.0, 1] {
            b.circle(d * 3.6, -18, 2.3, blink ? c.main : .hex(0xFFFFFF))
            if !blink { b.circle(d * 3.6 - 0.5, -18 - look, 1.2, ink) }
        }
        b.stroke(shape { p in p.move(to: pt(-2.6, -5.5)); p.addQuadCurve(to: pt(2.6, -5.5), control: pt(0, -3)) }, ink, 0.9)
    }
}
