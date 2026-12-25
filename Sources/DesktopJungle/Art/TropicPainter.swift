import CoreGraphics
import Foundation

/// The jungle's big leaves, and the monkey.
enum TropicPainter {
    private static let greens: [Shades] = [(.hex(0x6FBE5A), .hex(0x2F8F4E), .hex(0x17543A)), (.hex(0xA5D057), .hex(0x5FA845), .hex(0x2F8F4E)), (.hex(0x3F9A50), .hex(0x1F6B45), .hex(0x123F30))]

    /// A long leaf along a curve, torn in places like a banana leaf.
    private static func blade(_ b: Brush, _ from: CGPoint, _ bend: CGPoint, _ to: CGPoint, _ width: Double, _ tone: Int, _ style: ArtStyle) {
        func at(_ t: Double) -> CGPoint { let u = 1 - t; return pt(u * u * from.x + 2 * u * t * bend.x + t * t * to.x, u * u * from.y + 2 * u * t * bend.y + t * t * to.y) }
        func edge(_ t: Double, _ side: Double, _ w: Double) -> CGPoint {
            let c = at(t), d = at(min(1, t + 0.02)), e = at(max(0, t - 0.02)), a = atan2(d.y - e.y, d.x - e.x) + side * .pi / 2
            return pt(c.x + cos(a) * w, c.y + sin(a) * w)
        }
        func wide(_ t: Double) -> Double { width * pow(sin(pow(t, 0.8) * .pi), 0.6) }
        let n = 24
        b.solid(shape { p in
            p.move(to: from)
            for i in 1..<n { let t = Double(i) / Double(n); p.addLine(to: edge(t, -1, wide(t) * (i % 5 == 3 ? 0.62 : 1))) }
            p.addLine(to: to)
            for i in (1..<n).reversed() { let t = Double(i) / Double(n); p.addLine(to: edge(t, 1, wide(t) * (i % 6 == 2 ? 0.6 : 1))) }
            p.closeSubpath()
        }, greens[tone], style)
        b.stroke(shape { p in for i in 0...12 { p.begin(i == 0, at(Double(i) / 13)) } }, tone == 1 ? .hex(0xD5EE9A) : .hex(0x8CC84B), style == .pixel ? 2 : max(0.6, width * 0.09))
    }

    static func bananaPlant(_ b: Brush, _ x: Double, _ y: Double, _ h: Double, _ style: ArtStyle) {
        let top = pt(x + h * 0.03, y - h * 0.52)
        for (dx, dy, bx, by, tone) in [(-0.5, -0.4, -0.3, -0.98, 2), (0.52, -0.46, 0.32, -1.0, 2), (-0.44, -0.72, -0.2, -1.04, 0), (0.42, -0.78, 0.2, -1.05, 0), (0.05, -1.0, -0.06, -0.8, 1)] {
            blade(b, top, pt(x + bx * h, y + by * h), pt(x + dx * h, y + dy * h), h * 0.085, tone, style)
        }
        b.solid(shape { p in
            p.move(to: pt(x - h * 0.05, y)); p.addQuadCurve(to: pt(top.x - h * 0.028, top.y - h * 0.03), control: pt(x - h * 0.02, y - h * 0.3))
            p.addLine(to: pt(top.x + h * 0.028, top.y - h * 0.03)); p.addQuadCurve(to: pt(x + h * 0.055, y), control: pt(x + h * 0.05, y - h * 0.3)); p.closeSubpath()
        }, (.hex(0xC4E06A), .hex(0x8CC84B), .hex(0x4C7A38)), style)
        for (i, dx) in [-1.0, 0, 1, -0.5, 0.5].enumerated() { banana(b, top.x + h * 0.075 + dx * h * 0.03, top.y + h * (i < 3 ? 0.07 : 0.11), h * 0.1, 1.3 + dx * 0.25, style) }
    }

    /// Centred on the point; `n` long.
    static func banana(_ b: Brush, _ x: Double, _ y: Double, _ n: Double, _ angle: Double, _ style: ArtStyle) {
        b.isolated {
            b.ctx.translateBy(x: x, y: y); b.ctx.rotate(by: angle)
            b.solid(shape { p in
                p.move(to: pt(-n / 2, -n * 0.16)); p.addQuadCurve(to: pt(n / 2, -n * 0.16), control: pt(0, n * 0.62)); p.addQuadCurve(to: pt(-n / 2, -n * 0.16), control: pt(0, n * 0.1))
            }, (.hex(0xFFE68A), .hex(0xFFC933), .hex(0xD9902A)), style)
            if style != .pixel { b.circle(-n / 2, -n * 0.16, n * 0.07, .hex(0x6E4A25)) }
        }
    }

    /// A split leaf on a stem from the ground at (x, y).
    static func monstera(_ b: Brush, _ x: Double, _ y: Double, _ h: Double, lean: Double, _ style: ArtStyle, tone: Int = 0) {
        guard h > 5 else { return }
        let tip = pt(x + lean * h * 0.5, y - h * 0.62), s = h * 0.52
        b.stroke(shape { p in p.move(to: pt(x, y)); p.addQuadCurve(to: tip, control: pt(x + lean * h * 0.05, y - h * 0.45)) }, .hex(0x2F8F4E), style == .pixel ? 2 : max(1, h * 0.035))
        b.isolated {
            b.ctx.translateBy(x: tip.x, y: tip.y); b.ctx.rotate(by: -.pi / 2 + lean * 1.1)
            func half(_ t: Double) -> Double { s * 0.6 * pow(sin(pow(t, 0.62) * .pi), 0.75) }
            func outline(_ side: Double) -> [CGPoint] {
                var list: [CGPoint] = []
                for i in 0...20 {
                    let t = Double(i) / 20
                    list.append(pt(-s * 0.18 + s * 1.18 * t, side * half(t)))
                    if style != .pixel ? [7, 10, 13, 16].contains(i) : [8, 13].contains(i) { list.append(pt(-s * 0.18 + s * 1.18 * (t - 0.02), side * half(t) * 0.4)) }
                }
                return list
            }
            b.solid(shape { p in p.move(to: .zero); (outline(-1) + outline(1).reversed()).forEach { p.addLine(to: $0) }; p.closeSubpath() }, greens[tone], style)
            b.stroke(shape { p in p.move(to: .zero); p.addLine(to: pt(s * 0.9, 0)) }, .hex(0x8CC84B), style == .pixel ? 1.4 : max(0.5, s * 0.035))
        }
    }

    // MARK: Monkey

    private static let fur: Shades = (.hex(0xB07A4A), .hex(0x8A4B22), .hex(0x54300F)), skin = CGColor.hex(0xF7DCA4), ink = CGColor.hex(0x24160F)

    /// Sits on (0,0), looking left, with a banana. `chew` runs -1 to 1.
    static func monkey(_ b: Brush, _ style: ArtStyle, blink: Bool, chew: Double, flick: Double = 0, look: Double = 0) {
        b.isolated { b.ctx.translateBy(x: 5, y: 2); b.ctx.rotate(by: flick); tail(b, style) }
        b.solid(CGPath(ellipseIn: CGRect(x: -8, y: -16, width: 17, height: 21), transform: nil), fur, style)
        b.oval(-2, -5, 4.6, 7, skin)
        for x in [-6.0, 5] { b.solid(CGPath(ellipseIn: CGRect(x: x - 4.4, y: 0.4, width: 8, height: 4.6), transform: nil), fur, style) }
        b.isolated { b.ctx.translateBy(x: -1, y: -21 + chew * 0.35); b.ctx.rotate(by: look * 0.32); head(b, style, blink: blink) }
        banana(b, -10.5, -13.4 + chew * 0.3, 10, -1.0, style)
        b.stroke(shape { p in p.move(to: pt(4, -11)); p.addQuadCurve(to: pt(-8.6, -11 + chew * 0.3), control: pt(-2, -4.5)) }, fur.dark, 2.8)
        b.circle(-8.8, -11.2 + chew * 0.3, 1.9, skin)
    }

    /// On all fours, running left.
    static func runningMonkey(_ b: Brush, _ style: ArtStyle, gathered: Bool = false) {
        b.isolated { b.ctx.translateBy(x: 10, y: -9); b.ctx.rotate(by: 0.1); tail(b, style) }
        for (x, dx, far) in gathered ? [(-7.0, 5.0, true), (8, -6, true), (-5, 0, false), (9, -1, false)] : [(-7.0, -6.0, true), (8, 7, true), (-5, -10, false), (9, 11, false)] {
            b.stroke(shape { p in p.move(to: pt(x, -7)); p.addQuadCurve(to: pt(x + dx, 3), control: pt(x + dx * 0.2, 0)) }, far ? fur.dark : fur.main, 3.2)
            b.circle(x + dx, 3, 1.9, skin)
        }
        b.solid(CGPath(ellipseIn: CGRect(x: -12, y: -15, width: 25, height: 12.5), transform: nil), fur, style)
        b.isolated { b.ctx.translateBy(x: -14, y: -16); head(b, style, blink: false) }
    }

    private static func tail(_ b: Brush, _ style: ArtStyle) {
        let path = shape { p in
            p.move(to: pt(0, 0)); p.addCurve(to: pt(15, -14), control1: pt(12, 4), control2: pt(18, -4))
            p.addCurve(to: pt(8, -22), control1: pt(13, -21), control2: pt(9, -17)); p.addCurve(to: pt(15, -25), control1: pt(7, -28), control2: pt(14, -30))
        }
        b.shadow(style != .pixel, blur: 1.4, drop: 0.8, alpha: 0.35); b.stroke(path, fur.main, 3); b.shadow(false)
        if style == .botanical { b.stroke(path, fur.light, 0.9) }
    }

    private static func head(_ b: Brush, _ style: ArtStyle, blink: Bool) {
        for x in [-8.4, 8.0] { b.solid(CGPath(ellipseIn: CGRect(x: x - 3.6, y: -4.4, width: 7.2, height: 7.6), transform: nil), fur, style); b.circle(x, -0.6, 1.9, skin) }
        b.solid(CGPath(ellipseIn: CGRect(x: -8, y: -8.6, width: 16, height: 15.4), transform: nil), fur, style)
        if style != .pixel { b.stroke(shape { p in for d in [-2.0, 0, 2] { p.move(to: pt(d * 0.4, -7.6)); p.addQuadCurve(to: pt(d, -11), control: pt(d * 0.2, -9.6)) } }, fur.dark, 1) }
        for x in [-3.6, 1.6] { b.oval(x, -1.8, 3.2, 3.5, skin) }
        b.oval(-1.4, 2.6, 5.4, 3.7, skin)
        for x in [-3.8, 1.3] {
            if blink { b.stroke(shape { p in p.move(to: pt(x - 1.3, -1.8)); p.addLine(to: pt(x + 1.3, -1.8)) }, ink, 0.8) } else {
                b.circle(x, -1.8, style == .pixel ? 1.6 : 1.4, ink)
                if style != .pixel { b.circle(x - 0.5, -2.3, 0.5, .hex(0xFFFFFF)) }
            }
        }
        guard style != .pixel else { return }
        for x in [-2.4, -0.9] { b.circle(x, 1.2, 0.42, fur.dark) }
        b.stroke(shape { p in p.move(to: pt(-4.2, 3)); p.addQuadCurve(to: pt(1.4, 3), control: pt(-1.4, 5.8)) }, fur.dark, 0.7)
    }
}
