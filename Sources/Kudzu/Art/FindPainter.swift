import CoreGraphics
import Foundation

/// Draws the rare finds. Each stands on (0,0) and looks left.
enum FindPainter {
    static let size = CGSize(width: 84, height: 76)
    private static let ink = CGColor.hex(0x24160F), white = CGColor.hex(0xFFFFFF)
    private static let gold: Shades = (.hex(0xFFF0A8), .hex(0xFFC933), .hex(0xD9902A))

    static func picture(_ find: Find, style: ArtStyle, scale: Double) -> CGImage? {
        PixelArt.draw(width: size.width, height: size.height, origin: 0, style: style, scale: scale) { b in
            b.ctx.translateBy(x: size.width / 2, y: size.height - 5)
            draw(b, find, style)
        }
    }

    /// Only its outline, for the journal.
    static func silhouette(_ find: Find, style: ArtStyle, scale: Double) -> CGImage? {
        WorldPainter.tint(picture(find, style: style, scale: scale), [.hex(0x5F6B78)])
    }

    /// Four points of light, 16 points square.
    static func sparkle(style: ArtStyle) -> CGImage? {
        guard let b = Brush(size: 16, scale: 2) else { return nil }
        if style == .pixel {
            for r in [CGRect(x: 7, y: 2, width: 2, height: 12), CGRect(x: 2, y: 7, width: 12, height: 2)] { b.fill(CGPath(rect: r, transform: nil), .hex(0xFFF3B0)) }
            b.fill(CGPath(rect: CGRect(x: 6, y: 6, width: 4, height: 4), transform: nil), white)
        } else {
            b.fill(shape { p in for i in 0..<8 { let a = Double(i) * .pi / 4, r = i % 2 == 0 ? 7.6 : 1.7; p.begin(i == 0, pt(8 + cos(a) * r, 8 + sin(a) * r)) }; p.closeSubpath() }, .hex(0xFFF3B0))
            b.circle(8, 8, 1.8, white)
        }
        return b.image
    }

    private static func draw(_ b: Brush, _ find: Find, _ style: ArtStyle) {
        func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ c: Shades) { b.solid(CGPath(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2), transform: nil), c, style) }
        func blob(_ c: Shades, _ build: (CGMutablePath) -> Void) { b.solid(shape { p in build(p); p.closeSubpath() }, c, style) }
        func line(_ c: CGColor, _ w: Double, _ build: (CGMutablePath) -> Void) { b.stroke(shape(build), c, style == .pixel ? max(2, w) : w) }
        func fine(_ body: () -> Void) { if style != .pixel { body() } }
        func eye(_ x: Double, _ y: Double, _ r: Double = 1.6) { b.circle(x, y, style == .pixel ? r + 0.4 : r, ink); fine { b.circle(x - r * 0.35, y - r * 0.4, r * 0.35, white) } }

        switch find {
        // MARK: Jungle
        case .toucan:
            let coat: Shades = (.hex(0x4A5568), .hex(0x24303C), .hex(0x11181F))
            line(.hex(0x7FB8FF), 2) { p in for x in [-2.0, 4] { p.move(to: pt(x, -8)); p.addLine(to: pt(x, 0)); p.move(to: pt(x - 3, 0)); p.addLine(to: pt(x + 2, 0)) } }
            blob(coat) { p in p.move(to: pt(8, -14)); p.addLine(to: pt(23, 1)); p.addLine(to: pt(15, 2)); p.addLine(to: pt(2, -9)) }
            blob(coat) { p in p.move(to: pt(-8, -40)); p.addCurve(to: pt(13, -12), control1: pt(8, -46), control2: pt(18, -26)); p.addCurve(to: pt(-10, -18), control1: pt(9, -2), control2: pt(-9, -4)); p.addCurve(to: pt(-8, -40), control1: pt(-12, -26), control2: pt(-13, -36)) }
            blob((.hex(0xFFFFFF), .hex(0xFFF6E6), .hex(0xEAD7A4))) { p in p.move(to: pt(-10, -34)); p.addCurve(to: pt(-2, -20), control1: pt(-1, -38), control2: pt(3, -26)); p.addCurve(to: pt(-10, -34), control1: pt(-9, -14), control2: pt(-13, -26)) }
            blob((.hex(0xFFD968), .hex(0xF08A3C), .hex(0xDC3F36))) { p in p.move(to: pt(-8, -40)); p.addCurve(to: pt(-34, -24), control1: pt(-22, -46), control2: pt(-34, -36)); p.addCurve(to: pt(-9, -30), control1: pt(-28, -30), control2: pt(-18, -28)) }
            b.circle(-33, -26, 2.4, ink); line(.hex(0xB8501F), 0.9) { p in p.move(to: pt(-10, -34.5)); p.addQuadCurve(to: pt(-31, -30), control: pt(-22, -36)) }
            b.circle(-5.4, -36.6, 3.4, .hex(0x7FB8FF)); eye(-5.6, -36.6, 1.8)
        case .frog:
            let c: Shades = (.hex(0xC4E06A), .hex(0x5FA845), .hex(0x2F8F4E)), blue: Shades = (.hex(0x7FB8FF), .hex(0x3478D8), .hex(0x24408F)), foot = CGColor.hex(0xF08A3C)
            for d in [-1.0, 1] { oval(d * 13, -8, 7.5, 9, blue); line(foot, 2.6) { p in for k in [-4.0, 0, 4] { p.move(to: pt(d * 16, -1.5)); p.addLine(to: pt(d * 17 + k, 0.6)) } } }
            blob(c) { p in p.move(to: pt(0, 0)); p.addCurve(to: pt(-15, -17), control1: pt(-12, 0), control2: pt(-16, -8)); p.addCurve(to: pt(15, -17), control1: pt(-12, -31), control2: pt(12, -31)); p.addCurve(to: pt(0, 0), control1: pt(16, -8), control2: pt(12, 0)) }
            b.oval(0, -6, 9.5, 5.4, .hex(0xFFF6E6))
            line(c.dark, 1.2) { p in p.move(to: pt(-10, -14.5)); p.addQuadCurve(to: pt(10, -14.5), control: pt(0, -9)) }
            for d in [-1.0, 1] { oval(d * 9.4, -26, 5.4, 5.4, c); b.circle(d * 9.4, -26.4, 4, .hex(0xDC3F36)); b.oval(d * 9.4, -26.4, 1.1, 3.1, ink) }
            for d in [-1.0, 1] { line(c.dark, 2.8) { p in p.move(to: pt(d * 6, -7)); p.addLine(to: pt(d * 7, -1)) }; line(foot, 2.4) { p in for k in [-3.0, 0, 3] { p.move(to: pt(d * 7, -1)); p.addLine(to: pt(d * 7 + k, 1.4)) } } }
        case .idol:
            blob((.hex(0xA8987E), .hex(0x7A8C78), .hex(0x4A5F56))) { p in p.move(to: pt(-19, 1)); p.addLine(to: pt(-16, -9)); p.addLine(to: pt(16, -9)); p.addLine(to: pt(19, 1)) }
            blob(gold) { p in p.move(to: pt(-13, -9)); p.addLine(to: pt(-15, -28)); p.addLine(to: pt(-11, -45)); p.addLine(to: pt(11, -45)); p.addLine(to: pt(15, -28)); p.addLine(to: pt(13, -9)) }
            for (i, x) in [-10.0, -5, 0, 5, 10].enumerated() { blob(gold) { p in let h = [6.0, 9, 12, 9, 6][i]; p.move(to: pt(x - 3, -44)); p.addLine(to: pt(x, -45 - h)); p.addLine(to: pt(x + 3, -44)) } }
            for d in [-1.0, 1] { b.oval(d * 5.8, -34, 3.7, 3, ink); b.circle(d * 5.8, -34, 1.5, .hex(0x3FE0A8)); line(gold.dark, 1.6) { p in p.move(to: pt(d * 2, -38.4)); p.addLine(to: pt(d * 10, -40.4)) } }
            line(gold.dark, 2) { p in p.move(to: pt(0, -34)); p.addLine(to: pt(-1.6, -27)); p.addLine(to: pt(1.8, -27)) }
            b.fill(CGPath(rect: CGRect(x: -7, y: -23, width: 14, height: 5.4), transform: nil), ink)
            for x in [-5.0, -1.7, 1.6, 4.9] { b.fill(CGPath(rect: CGRect(x: x - 1.2, y: -23, width: 2.5, height: 2.6), transform: nil), white) }
            line(gold.dark, 1.2) { p in p.move(to: pt(-12, -14)); p.addLine(to: pt(12, -14)) }
        // MARK: Forest and winter
        case .fox, .arcticFox:
            let snow = find == .arcticFox, c: Shades = snow ? (.hex(0xFFFFFF), .hex(0xE3F1FC), .hex(0xA9C4DE)) : (.hex(0xF0A560), .hex(0xE0752C), .hex(0xA8471A)), sock = snow ? CGColor.hex(0xB9D6EE) : ink
            blob(c) { p in p.move(to: pt(9, -5)); p.addCurve(to: pt(34, -26), control1: pt(26, 6), control2: pt(37, -10)); p.addCurve(to: pt(14, -14), control1: pt(28, -18), control2: pt(22, -20)) }
            blob((white, .hex(0xFFF6E6), .hex(0xEAD7A4))) { p in p.move(to: pt(34, -26)); p.addQuadCurve(to: pt(32.6, -11), control: pt(36, -17)); p.addQuadCurve(to: pt(27.4, -20), control: pt(29, -15)) }
            blob(c) { p in p.move(to: pt(-9, 0)); p.addCurve(to: pt(-6, -26), control1: pt(-10, -10), control2: pt(-9, -20)); p.addCurve(to: pt(14, 0), control1: pt(8, -24), control2: pt(17, -12)) }
            blob((white, .hex(0xFFF6E6), .hex(0xEAD7A4))) { p in p.move(to: pt(-9, -5)); p.addCurve(to: pt(-7, -23), control1: pt(-11, -12), control2: pt(-9, -19)); p.addCurve(to: pt(-3, -6), control1: pt(1, -18), control2: pt(1, -10)) }
            for x in [-7.4, -1.6] { line(sock, 3.4) { p in p.move(to: pt(x, -7)); p.addLine(to: pt(x - 0.4, -0.6)) } }
            for (x, t) in [(-14.5, -3.0), (0, 3.4)] {
                blob(c) { p in p.move(to: pt(x - 4.6, -35)); p.addLine(to: pt(x + t, -48)); p.addLine(to: pt(x + 5, -34)) }
                b.fill(shape { p in p.move(to: pt(x - 1.8, -37)); p.addLine(to: pt(x + t * 0.8, -44)); p.addLine(to: pt(x + 2.4, -36.4)); p.closeSubpath() }, sock)
            }
            blob(c) { p in p.move(to: pt(6, -31)); p.addCurve(to: pt(-10, -40), control1: pt(5, -38), control2: pt(-2, -40)); p.addCurve(to: pt(-19, -31), control1: pt(-16, -40), control2: pt(-19, -36)); p.addLine(to: pt(-25, -23)); p.addCurve(to: pt(6, -31), control1: pt(-15, -17), control2: pt(4, -18)) }
            b.fill(shape { p in p.move(to: pt(-24.4, -23)); p.addCurve(to: pt(3, -26), control1: pt(-15, -26), control2: pt(-6, -28)); p.addCurve(to: pt(-24.4, -23), control1: pt(-1, -18.6), control2: pt(-16, -18)); p.closeSubpath() }, .hex(0xFFFFFF))
            b.circle(-25, -23.6, 2.1, ink); eye(-13.4, -30.4); eye(-3.2, -30.4)
        case .deer:
            let c: Shades = (.hex(0xE0924E), .hex(0xB9702F), .hex(0x7A4320)), horn = CGColor.hex(0xEAD7A4)
            for (x, d) in [(-6.0, 0.0), (15, 1)] { line(c.dark, 3) { p in p.move(to: pt(x + 3, -18)); p.addLine(to: pt(x + 3.4 + d, 0)) } }
            blob(c) { p in p.move(to: pt(-9, -30)); p.addCurve(to: pt(20, -28), control1: pt(2, -35), control2: pt(18, -35)); p.addCurve(to: pt(-7, -14), control1: pt(23, -10), control2: pt(0, -13)); p.addCurve(to: pt(-9, -30), control1: pt(-12, -18), control2: pt(-12, -24)) }
            for (x, d) in [(-8.0, 0.0), (17, 0)] { line(c.main, 3.4) { p in p.move(to: pt(x, -17)); p.addLine(to: pt(x + d, -0.6)) }; line(ink, 3.4) { p in p.move(to: pt(x + d, -1)); p.addLine(to: pt(x + d, 0)) } }
            blob(c) { p in p.move(to: pt(-10, -18)); p.addLine(to: pt(-15, -44)); p.addLine(to: pt(-7, -46)); p.addCurve(to: pt(3, -29), control1: pt(-6, -36), control2: pt(-2, -32)) }
            for d in [-1.0, 1] { line(horn, 1.9) { p in
                p.move(to: pt(-9 + d * 2, -51)); p.addCurve(to: pt(-9 + d * 11, -66), control1: pt(-9 + d * 3, -58), control2: pt(-9 + d * 11, -58))
                p.move(to: pt(-9 + d * 4.6, -57.6)); p.addLine(to: pt(-9 + d * 3.4, -65)); p.move(to: pt(-9 + d * 9, -60.4)); p.addLine(to: pt(-9 + d * 15, -63))
            } }
            for (x, t) in [(-15.5, -8.0), (-3.6, 8)] { blob(c) { p in p.move(to: pt(x, -51)); p.addQuadCurve(to: pt(x + t, -52), control: pt(x + t * 0.4, -57)); p.addQuadCurve(to: pt(x, -47), control: pt(x + t * 0.6, -46)) } }
            blob(c) { p in p.move(to: pt(-4, -48)); p.addCurve(to: pt(-15, -50), control1: pt(-5, -54), control2: pt(-13, -54)); p.addCurve(to: pt(-23, -37), control1: pt(-17, -46), control2: pt(-23, -43)); p.addCurve(to: pt(-4, -48), control1: pt(-20, -33), control2: pt(-5, -37)) }
            b.oval(-20.4, -37.4, 3.4, 2.6, .hex(0xFFF0DA)); b.circle(-22.4, -39, 1.7, ink); eye(-12.4, -46.4)
            for (x, y) in [(1.0, -28.0), (8, -29), (14, -26), (5, -23), (12, -21.4)] { b.circle(x, y, 1.3, .hex(0xFFF0DA)) }
            b.oval(21, -28, 2.4, 3.6, white)
        case .blueMushroom:
            let c: Shades = (.hex(0xBEEBFF), .hex(0x3478D8), .hex(0x24408F))
            func one(_ x: Double, _ h: Double, _ s: Double) {
                blob((white, .hex(0xF4EAD2), .hex(0xC9B997))) { p in p.move(to: pt(x - s * 0.3, 1)); p.addQuadCurve(to: pt(x - s * 0.2, -h), control: pt(x - s * 0.14, -h * 0.5)); p.addLine(to: pt(x + s * 0.2, -h)); p.addQuadCurve(to: pt(x + s * 0.34, 1), control: pt(x + s * 0.14, -h * 0.5)) }
                blob(c) { p in p.move(to: pt(x - s, -h + 2)); p.addCurve(to: pt(x + s, -h + 2), control1: pt(x - s * 0.9, -h - s * 1.35), control2: pt(x + s * 0.9, -h - s * 1.35)); p.addQuadCurve(to: pt(x - s, -h + 2), control: pt(x, -h + s * 0.45)) }
                for (dx, dy, r) in [(-0.5, -0.32, 0.13), (0, -0.66, 0.17), (0.46, -0.3, 0.12), (-0.08, -0.18, 0.09)] { b.circle(x + dx * s, -h + dy * s, r * s, .hex(0xE3F1FC)) }
            }
            one(12, 13, 9); one(-15, 10, 7); one(-2, 27, 18)
        case .seal:
            let c: Shades = style == .pixel ? (.hex(0xE3F1FC), .hex(0xB9D6EE), .hex(0xA8987E)) : (.hex(0xDCE6EE), .hex(0x9FB2C4), .hex(0x64788C))
            blob(c) { p in p.move(to: pt(22, -7)); p.addQuadCurve(to: pt(36, -15), control: pt(28, -13)); p.addQuadCurve(to: pt(33, -5), control: pt(33, -9)); p.addQuadCurve(to: pt(36, 1), control: pt(36, -2)); p.addQuadCurve(to: pt(20, -1), control: pt(28, 0)) }
            blob(c) { p in p.move(to: pt(-23, -18)); p.addCurve(to: pt(-2, -23), control1: pt(-24, -36), control2: pt(-6, -36)); p.addCurve(to: pt(27, -3), control1: pt(10, -18), control2: pt(22, -16)); p.addCurve(to: pt(-18, 0), control1: pt(20, 2), control2: pt(-10, 1)); p.addCurve(to: pt(-23, -18), control1: pt(-23, -4), control2: pt(-23, -10)) }
            blob(c) { p in p.move(to: pt(-5, -9)); p.addQuadCurve(to: pt(-15, 1.4), control: pt(-6, 0)); p.addQuadCurve(to: pt(4, -5), control: pt(0, 1)) }
            b.oval(-18.4, -18.4, 5.4, 3.6, .hex(0xF4F8FC)); b.oval(-21, -21, 2.1, 1.5, ink)
            fine { line(c.dark, 0.6) { p in for k in [-1.4, 0.4, 2] { p.move(to: pt(-16, -18 + k * 0.6)); p.addLine(to: pt(-7, -18 + k * 1.8)) } } }
            eye(-19.6, -26, 2); eye(-10.6, -26, 2)
            for (x, y) in [(6.0, -12.0), (12, -8.6), (3, -8), (17, -6)] { b.circle(x, y, 1.3, c.dark) }
        case .present:
            let c: Shades = (.hex(0xF07A6A), .hex(0xDC3F36), .hex(0x9E2A22))
            b.solid(CGPath(rect: CGRect(x: -18, y: -26, width: 36, height: 27), transform: nil), c, style); b.solid(CGPath(rect: CGRect(x: -20.5, y: -33, width: 41, height: 9), transform: nil), c, style)
            b.fill(CGPath(rect: CGRect(x: -3.4, y: -33, width: 6.8, height: 34), transform: nil), gold.main)
            for d in [-1.0, 1] { blob(gold) { p in p.move(to: pt(0, -33)); p.addCurve(to: pt(0, -33), control1: pt(d * 22, -34), control2: pt(d * 12, -52)) } }
            oval(0, -34, 3.4, 3, gold)
            blob((.hex(0x8CC84B), .hex(0x2F8F4E), .hex(0x1F6B45))) { p in p.move(to: pt(6, -35)); p.addQuadCurve(to: pt(18, -40), control: pt(10, -43)); p.addQuadCurve(to: pt(6, -35), control: pt(15, -33)) }
            for (x, y) in [(7.0, -36.0), (4.4, -38)] { b.circle(x, y, 1.9, .hex(0xDC3F36)) }
        // MARK: Desert
        case .scorpion:
            let c: Shades = (.hex(0xD98A4A), .hex(0x8A4B22), .hex(0x4A2C16))
            line(c.dark, 1.8) { p in for x in [-5.0, 0, 5, 10] { p.move(to: pt(x, -8)); p.addQuadCurve(to: pt(x - 4, 0), control: pt(x - 7, -8)) } }
            for (x, y, r) in [(17.0, -10.0, 4.4), (24, -15, 4), (28, -22, 3.7), (27.4, -29.6, 3.4), (22, -35, 3.2)] { oval(x, y, r, r, c) }
            blob((.hex(0xFFD08A), .hex(0xF0913C), .hex(0xB8501F))) { p in p.move(to: pt(21, -40)); p.addQuadCurve(to: pt(10, -34), control: pt(13, -43)); p.addQuadCurve(to: pt(20, -34), control: pt(16, -36)) }
            blob(c) { p in p.move(to: pt(-13, -8)); p.addCurve(to: pt(17, -9), control1: pt(-9, -18), control2: pt(10, -17)); p.addCurve(to: pt(-13, -8), control1: pt(12, -1), control2: pt(-8, -1)) }
            fine { line(c.dark, 0.9) { p in for x in [-3.0, 2, 7, 12] { p.move(to: pt(x, -13.6)); p.addQuadCurve(to: pt(x, -4), control: pt(x + 2.6, -9)) } } }
            for (y, k) in [(-7.0, 0.0), (-10, -7)] {
                line(c.main, 2.6) { p in p.move(to: pt(-10, y)); p.addQuadCurve(to: pt(-23, y + k), control: pt(-17, y + 3)) }
                blob(c) { p in p.move(to: pt(-21, y + k + 3)); p.addCurve(to: pt(-34, y + k - 5), control1: pt(-26, y + k + 5), control2: pt(-33, y + k + 3)); p.addLine(to: pt(-28, y + k - 1.4)); p.addLine(to: pt(-29, y + k - 7)); p.addCurve(to: pt(-21, y + k + 3), control1: pt(-22, y + k - 7), control2: pt(-19, y + k - 2)) }
            }
            eye(-9.4, -10.4, 1.3)
        case .camel:
            let c: Shades = (.hex(0xF0CF94), .hex(0xD9A866), .hex(0x9A6A3A))
            for x in [-4.0, 17] { line(c.dark, 3.6) { p in p.move(to: pt(x, -20)); p.addLine(to: pt(x + 0.6, 0)) } }
            line(c.dark, 1.8) { p in p.move(to: pt(23, -27)); p.addQuadCurve(to: pt(27, -13), control: pt(28, -22)) }
            blob(c) { p in
                p.move(to: pt(-10, -28)); p.addCurve(to: pt(3, -30), control1: pt(-7, -47), control2: pt(1, -47)); p.addCurve(to: pt(20, -30), control1: pt(6, -48), control2: pt(18, -48))
                p.addCurve(to: pt(21, -17), control1: pt(25, -28), control2: pt(25, -20)); p.addCurve(to: pt(-8, -17), control1: pt(12, -12), control2: pt(0, -12)); p.addCurve(to: pt(-10, -28), control1: pt(-12, -20), control2: pt(-12, -24))
            }
            for x in [-8.0, 21] { line(c.main, 4) { p in p.move(to: pt(x, -18)); p.addLine(to: pt(x, -0.8)) } }
            line(c.main, 7) { p in p.move(to: pt(-7, -23)); p.addCurve(to: pt(-20, -44), control1: pt(-21, -18), control2: pt(-20, -30)) }
            blob(c) { p in p.move(to: pt(-15, -48)); p.addCurve(to: pt(-24, -51), control1: pt(-16, -53), control2: pt(-21, -53)); p.addCurve(to: pt(-34, -42), control1: pt(-29, -49), control2: pt(-34, -47)); p.addCurve(to: pt(-15, -44), control1: pt(-32, -37), control2: pt(-17, -39)) }
            blob(c) { p in p.move(to: pt(-17, -49)); p.addLine(to: pt(-13, -55)); p.addLine(to: pt(-13, -47)) }
            line(c.dark, 0.9) { p in p.move(to: pt(-33, -41.6)); p.addQuadCurve(to: pt(-26, -41.6), control: pt(-29, -39.6)) }
            b.circle(-32, -45, 0.9, ink); eye(-23.4, -47.4)
            b.solid(shape { p in p.move(to: pt(-3, -30)); p.addQuadCurve(to: pt(9, -30), control: pt(3, -26)); p.addLine(to: pt(11, -19)); p.addQuadCurve(to: pt(-4, -19), control: pt(3, -15)); p.closeSubpath() }, (.hex(0xF07A6A), .hex(0xDC3F36), .hex(0x9E2A22)), style)
            line(gold.main, 1.4) { p in p.move(to: pt(-3.6, -21.4)); p.addQuadCurve(to: pt(10.4, -21.4), control: pt(3, -17.4)) }
        case .lamp:
            b.ctx.translateBy(x: 5, y: 0)
            line(gold.main, 3) { p in p.move(to: pt(14, -18)); p.addCurve(to: pt(15, -6), control1: pt(30, -25), control2: pt(28, -4)) }
            blob(gold) { p in p.move(to: pt(-9, 1)); p.addQuadCurve(to: pt(-3, -5), control: pt(-4, -1)); p.addLine(to: pt(5, -5)); p.addQuadCurve(to: pt(11, 1), control: pt(6, -1)) }
            blob(gold) { p in p.move(to: pt(-33, -21)); p.addQuadCurve(to: pt(-15, -17), control: pt(-24, -20)); p.addCurve(to: pt(18, -15), control1: pt(-8, -22), control2: pt(14, -23)); p.addCurve(to: pt(-8, -4), control1: pt(17, -5), control2: pt(4, -3)); p.addCurve(to: pt(-33, -21), control1: pt(-22, -5), control2: pt(-24, -13)) }
            blob(gold) { p in p.move(to: pt(-8, -19)); p.addCurve(to: pt(11, -19), control1: pt(-6, -29), control2: pt(9, -29)) }
            oval(1.5, -28, 2.6, 2.6, gold); b.circle(0, -12.4, 2.6, .hex(0xDC3F36)); for d in [-7.0, 7] { b.circle(d, -12.4, 1.6, .hex(0x3478D8)) }
            for (x, y, r) in [(-35.0, -28.0, 3.4), (-32, -36, 4.6), (-36, -45, 5.4), (-30, -54, 4.4)] { b.circle(x, y, r, .hex(0xBEEBFF, style == .pixel ? 1 : 0.65)) }
        // MARK: Ocean
        case .seahorse:
            let c: Shades = (.hex(0xFFE68A), .hex(0xF0A93C), .hex(0xC96F33))
            blob((.hex(0xFFD08A), .hex(0xF07A2C), .hex(0xB8501F))) { p in p.move(to: pt(7, -34)); p.addQuadCurve(to: pt(17, -31), control: pt(15, -39)); p.addQuadCurve(to: pt(7, -23), control: pt(16, -23)) }
            line(c.main, 5) { p in p.move(to: pt(4, -20)); p.addCurve(to: pt(-4, -2), control1: pt(8, -10), control2: pt(6, -1)); p.addCurve(to: pt(-6, -9), control1: pt(-11, -2), control2: pt(-11, -9)) }
            blob(c) { p in p.move(to: pt(-6, -47)); p.addCurve(to: pt(9, -30), control1: pt(6, -48), control2: pt(10, -40)); p.addCurve(to: pt(5, -13), control1: pt(9, -23), control2: pt(8, -18)); p.addCurve(to: pt(-8, -30), control1: pt(-4, -14), control2: pt(-9, -22)); p.addCurve(to: pt(-6, -47), control1: pt(-4, -36), control2: pt(-6, -40)) }
            blob(c) { p in p.move(to: pt(5, -49)); p.addCurve(to: pt(-10, -56), control1: pt(5, -57), control2: pt(-4, -60)); p.addLine(to: pt(-23, -47)); p.addLine(to: pt(-22, -43)); p.addLine(to: pt(-9, -45)); p.addCurve(to: pt(5, -49), control1: pt(-4, -42), control2: pt(3, -43)) }
            for (x, y) in [(-6.0, -58.0), (-1, -59), (3.4, -56)] { blob(c) { p in p.move(to: pt(x - 2, y + 2)); p.addLine(to: pt(x + 1.4, y - 5)); p.addLine(to: pt(x + 2.6, y + 3)) } }
            fine { line(c.dark, 0.9) { p in for (y, l, r) in [(-37.0, -5.0, 8.0), (-32, -7, 8.4), (-27, -7, 8), (-22, -4.6, 7)] { p.move(to: pt(l, y)); p.addQuadCurve(to: pt(r, y), control: pt(1, y + 2.6)) } } }
            eye(-6.6, -51, 2)
        case .octopus:
            let c: Shades = (.hex(0xE8C4FF), .hex(0xA58BE0), .hex(0x6A4FB0))
            for (i, x) in [-14.0, -8, -2.6, 2.6, 8, 14].enumerated() {
                let out = [-31.0, -20, -8, 8, 20, 31][i], curl = x < 0 ? -1.0 : 1
                line(i % 2 == 0 ? c.dark : c.main, 5.4) { p in p.move(to: pt(x, -14)); p.addCurve(to: pt(out, -2), control1: pt(x, -1), control2: pt(out - curl * 8, 0)); p.addQuadCurve(to: pt(out + curl * 1, -8), control: pt(out + curl * 5, -4)) }
            }
            blob(c) { p in p.move(to: pt(-15, -13)); p.addCurve(to: pt(-16, -36), control1: pt(-13, -20), control2: pt(-19, -26)); p.addCurve(to: pt(16, -36), control1: pt(-12, -58), control2: pt(12, -58)); p.addCurve(to: pt(15, -13), control1: pt(19, -26), control2: pt(13, -20)); p.addQuadCurve(to: pt(-15, -13), control: pt(0, -6)) }
            for (x, y, r) in [(8.0, -44.0, 2.6), (12, -37, 1.8), (3, -48, 1.6)] { b.circle(x, y, r, c.dark) }
            for x in [-7.0, 5] { b.oval(x, -26, 4.2, 5, white); b.circle(x - 0.9, -25.4, 2.4, ink); fine { b.circle(x - 1.7, -26.6, 0.8, white) } }
            line(c.dark, 1.3) { p in p.move(to: pt(-4, -17.4)); p.addQuadCurve(to: pt(2.4, -17.4), control: pt(-0.8, -14)) }
        case .chest:
            let c: Shades = (.hex(0xC98C4C), .hex(0x8A4B22), .hex(0x54300F))
            blob(c) { p in p.move(to: pt(-24, -25)); p.addCurve(to: pt(24, -25), control1: pt(-26, -50), control2: pt(26, -50)) }
            b.fill(CGPath(rect: CGRect(x: -22, y: -28, width: 44, height: 9), transform: nil), .hex(0x3E2010))
            for (x, y) in [(-16.0, -23.0), (-9, -26), (-2, -25), (5, -27), (12, -24.6), (17.4, -22.6), (-12, -22), (1, -22), (9, -21.6)] { oval(x, y, 4, 3.4, gold) }
            b.circle(-5.4, -28, 2.6, .hex(0xDC3F36)); b.circle(14, -28, 2.4, .hex(0x3FA873))
            b.solid(CGPath(rect: CGRect(x: -24, y: -20, width: 48, height: 21), transform: nil), c, style)
            for x in [-19.0, 15] { b.fill(CGPath(rect: CGRect(x: x, y: -20, width: 4.4, height: 21), transform: nil), gold.main) }
            fine { line(c.dark, 0.9) { p in p.move(to: pt(-24, -10)); p.addLine(to: pt(24, -10)) } }
            b.solid(CGPath(rect: CGRect(x: -5, y: -21, width: 10, height: 10), transform: nil), gold, style); b.circle(0, -17, 1.6, ink); line(ink, 1.3) { p in p.move(to: pt(0, -17)); p.addLine(to: pt(0, -13.6)) }
        // MARK: Spring
        case .duckling:
            let c: Shades = (.hex(0xFFF0A8), .hex(0xFFD23F), .hex(0xE0A02A)), bill = CGColor.hex(0xF08A3C)
            for x in [-3.0, 5] { line(bill, 2) { p in p.move(to: pt(x, -6)); p.addLine(to: pt(x, 0)); p.addLine(to: pt(x - 4, 0.6)) } }
            blob(c) { p in p.move(to: pt(-13, -17)); p.addCurve(to: pt(21, -23), control1: pt(-2, -22), control2: pt(13, -18)); p.addCurve(to: pt(0, -3), control1: pt(21, -8), control2: pt(12, -3)); p.addCurve(to: pt(-13, -17), control1: pt(-10, -3), control2: pt(-14, -9)) }
            blob(c) { p in p.move(to: pt(0, -17)); p.addQuadCurve(to: pt(15, -16), control: pt(9, -20)); p.addQuadCurve(to: pt(0, -17), control: pt(7, -5)) }
            oval(-9, -28, 10.5, 10, c)
            line(c.main, 1.6) { p in for d in [-2.0, 0.6] { p.move(to: pt(-8, -37)); p.addQuadCurve(to: pt(-7 + d * 2, -42), control: pt(-8 + d, -39)) } }
            b.fill(shape { p in p.move(to: pt(-18, -29)); p.addQuadCurve(to: pt(-28, -26), control: pt(-24, -30)); p.addQuadCurve(to: pt(-17, -23.6), control: pt(-23, -22.6)); p.closeSubpath() }, bill)
            eye(-12.4, -30.4, 1.9); fine { b.oval(-7, -25.6, 2.4, 1.6, .hex(0xF8A8C4, 0.7)) }
        case .snail:
            let c: Shades = (.hex(0xF7DCA4), .hex(0xD9B27A), .hex(0xA87E4A)), shell: Shades = (.hex(0xFFB3C4), .hex(0xE0708F), .hex(0x9E3A5E))
            line(c.main, 2) { p in p.move(to: pt(-21, -17)); p.addLine(to: pt(-26, -28)); p.move(to: pt(-17, -18)); p.addLine(to: pt(-16, -30)) }
            blob(c) { p in p.move(to: pt(32, 1)); p.addCurve(to: pt(-9, -7), control1: pt(20, -7), control2: pt(4, -7)); p.addCurve(to: pt(-15, -19), control1: pt(-12, -12), control2: pt(-10, -18)); p.addCurve(to: pt(-24, 1), control1: pt(-30, -21), control2: pt(-32, -1)) }
            for (x, y) in [(-26.4, -29.0), (-16, -31)] { b.circle(x, y, 2.5, white); b.circle(x - 0.6, y, 1.4, ink) }
            oval(7, -19, 17, 16.5, shell)
            line(.hex(0xFFE3EA), 2.4) { p in for i in 0...40 { let q = Double(i) / 40, a = q * 13 + 0.6, r = 13.6 * (1 - q); p.begin(i == 0, pt(7 + cos(a) * r, -19 + sin(a) * r)) } }
            line(c.dark, 1) { p in p.move(to: pt(-26, -8.6)); p.addQuadCurve(to: pt(-20, -8), control: pt(-23, -5.4)) }
        case .egg:
            line(.hex(0x5FA845), 2) { p in for x in stride(from: -18.0, through: 18, by: 4) { p.move(to: pt(x, 1)); p.addLine(to: pt(x + (Int(x) % 8 == 0 ? 3 : -3), -8)) } }
            let egg = shape { p in p.move(to: pt(0, -42)); p.addCurve(to: pt(0, 1), control1: pt(20, -40), control2: pt(23, 1)); p.addCurve(to: pt(0, -42), control1: pt(-23, 1), control2: pt(-20, -40)); p.closeSubpath() }
            b.solid(egg, (.hex(0xE3F1FC), .hex(0x7FB8FF), .hex(0x3478D8)), style)
            b.isolated {
                b.ctx.addPath(egg); b.ctx.clip()
                b.fill(CGPath(rect: CGRect(x: -24, y: -28, width: 48, height: 14), transform: nil), .hex(0xFFF6E6))
                line(.hex(0xF0759C), 3) { p in for i in 0...12 { p.begin(i == 0, pt(-24 + Double(i) * 4, i % 2 == 0 ? -17.4 : -24.4)) } }
                for i in 0..<5 { b.circle(-16 + Double(i) * 8, -8, 2.2, .hex(0xFFC933)); b.circle(-12 + Double(i) * 6, -33, 1.9, .hex(0xFFC933)) }
            }
            line(.hex(0x8CC84B), 2) { p in for x in [-15.0, -8, 9, 16] { p.move(to: pt(x, 1)); p.addLine(to: pt(x + 2, -6)) } }
        // MARK: Summer
        case .turtle:
            let c: Shades = (.hex(0xC4E06A), .hex(0x8CB84B), .hex(0x4C7A38)), shell: Shades = (.hex(0x5FBF8A), .hex(0x2C8A62), .hex(0x174634))
            for (x, d) in [(-11.0, -5.0), (13, 4)] { blob(c) { p in p.move(to: pt(x - 4, -8)); p.addQuadCurve(to: pt(x + d - 4, 1), control: pt(x - 6, -3)); p.addLine(to: pt(x + d + 4, 1)); p.addQuadCurve(to: pt(x + 5, -8), control: pt(x + 6, -3)) } }
            blob(c) { p in p.move(to: pt(20, -8)); p.addLine(to: pt(30, -3)); p.addLine(to: pt(19, -3)) }
            blob(c) { p in p.move(to: pt(-15, -10)); p.addCurve(to: pt(-24, -25), control1: pt(-18, -14), control2: pt(-16, -26)); p.addCurve(to: pt(-33, -14), control1: pt(-31, -25), control2: pt(-35, -20)); p.addCurve(to: pt(-14, -4), control1: pt(-30, -8), control2: pt(-22, -4)) }
            let dome = shape { p in p.move(to: pt(-19, -7)); p.addCurve(to: pt(23, -7), control1: pt(-17, -37), control2: pt(20, -37)); p.addQuadCurve(to: pt(-19, -7), control: pt(2, -1)); p.closeSubpath() }
            b.solid(dome, shell, style)
            b.isolated { b.ctx.addPath(dome); b.ctx.clip(); line(.hex(0x8FE0B0), 1.5) { p in
                p.move(to: pt(-6, -30)); p.addLine(to: pt(-8, -19)); p.addLine(to: pt(2, -13)); p.addLine(to: pt(12, -19)); p.addLine(to: pt(10, -30)); p.move(to: pt(-8, -19)); p.addLine(to: pt(-20, -15)); p.move(to: pt(12, -19)); p.addLine(to: pt(24, -15)); p.move(to: pt(2, -13)); p.addLine(to: pt(2, 0))
            } }
            eye(-27, -18.6, 1.8); line(c.dark, 1) { p in p.move(to: pt(-33, -13)); p.addQuadCurve(to: pt(-26, -11.6), control: pt(-29, -10.4)) }
        case .seagull:
            let c: Shades = (white, .hex(0xF4F6F8), .hex(0xC3D0DC)), wing: Shades = style == .pixel ? (.hex(0xB9D6EE), .hex(0xB9D6EE), .hex(0xB9D6EE)) : (.hex(0xC3D0DC), .hex(0x8FA2B5), .hex(0x64788C)), bill = CGColor.hex(0xF08A3C)
            for x in [-2.0, 5] { line(bill, 1.9) { p in p.move(to: pt(x, -9)); p.addLine(to: pt(x, 0)); p.addLine(to: pt(x - 4.4, 0.6)) } }
            blob(c) { p in p.move(to: pt(-15, -39)); p.addCurve(to: pt(-2, -27), control1: pt(-8, -44), control2: pt(-3, -36)); p.addCurve(to: pt(27, -13), control1: pt(9, -26), control2: pt(20, -20)); p.addCurve(to: pt(-10, -13), control1: pt(14, -5), control2: pt(-4, -5)); p.addCurve(to: pt(-15, -39), control1: pt(-16, -20), control2: pt(-20, -34)) }
            blob(wing) { p in p.move(to: pt(-3, -23)); p.addCurve(to: pt(33, -15), control1: pt(10, -27), control2: pt(22, -20)); p.addCurve(to: pt(-3, -23), control1: pt(16, -9), control2: pt(0, -10)) }
            b.fill(shape { p in p.move(to: pt(33, -15)); p.addLine(to: pt(22, -19)); p.addLine(to: pt(20, -13.4)); p.closeSubpath() }, ink)
            b.fill(shape { p in p.move(to: pt(-17, -37.6)); p.addQuadCurve(to: pt(-28, -32), control: pt(-26, -38)); p.addLine(to: pt(-17, -33)); p.closeSubpath() }, .hex(0xFFC933)); b.circle(-25.4, -33.6, 1.3, .hex(0xDC3F36))
            eye(-12.6, -37, 1.6)
        case .bottle:
            let glass: Shades = (.hex(0xD6F5E6, style == .pixel ? 1 : 0.85), .hex(0x8FD6BC, style == .pixel ? 1 : 0.6), .hex(0x3FA88A, style == .pixel ? 1 : 0.75))
            b.isolated {
                b.ctx.translateBy(x: 0, y: -11); b.ctx.rotate(by: -0.3)
                b.solid(CGPath(roundedRect: CGRect(x: -7, y: -5.6, width: 25, height: 11.4), cornerWidth: 2, cornerHeight: 2, transform: nil), (white, .hex(0xF4EAD2), .hex(0xC9B997)), style)
                line(.hex(0xDC3F36), 2) { p in p.move(to: pt(5, -5.6)); p.addLine(to: pt(5, 5.8)) }
                blob(glass) { p in p.move(to: pt(-31, -4)); p.addLine(to: pt(-19, -4)); p.addQuadCurve(to: pt(-9, -11), control: pt(-14, -5)); p.addLine(to: pt(20, -11)); p.addQuadCurve(to: pt(25, 0), control: pt(25, -10)); p.addQuadCurve(to: pt(20, 11), control: pt(25, 10)); p.addLine(to: pt(-9, 11)); p.addQuadCurve(to: pt(-19, 4), control: pt(-14, 5)); p.addLine(to: pt(-31, 4)) }
                b.solid(CGPath(rect: CGRect(x: -35, y: -3.6, width: 8, height: 7.2), transform: nil), (.hex(0xEBC07C), .hex(0xC98C4C), .hex(0x8A4B22)), style)
                fine { line(.hex(0xFFFFFF, 0.8), 1.6) { p in p.move(to: pt(-7, -7.6)); p.addLine(to: pt(15, -7.6)) } }
            }
            blob(DesertPainter.sand) { p in p.move(to: pt(-14, 2)); p.addCurve(to: pt(34, 2), control1: pt(-4, -9), control2: pt(20, -12)) }
            SummerPainter.shell(b, -20, -1.6, 4, style)
        // MARK: Autumn
        case .hedgehog:
            let c: Shades = (.hex(0xF7DCA4), .hex(0xE0B47A), .hex(0xA87E4A)), quill: Shades = (.hex(0xB07A4A), .hex(0x6E4A25), .hex(0x3E2814))
            for x in [-11.0, -4, 9, 16] { b.oval(x, -0.6, 3.4, 1.8, c.dark) }
            blob(quill) { p in for i in 0...24 { let a = -Double.pi * (0.06 + 0.9 * Double(i) / 24), r = i % 2 == 0 ? 1.0 : 0.84; p.begin(i == 0, pt(6 + cos(a) * 25 * r, -5 + sin(a) * 29 * r)) }; p.addQuadCurve(to: pt(28, -4), control: pt(6, 5)) }
            fine { line(.hex(0xD9A866), 1) { p in for (x, y) in [(-6.0, -20.0), (2, -26), (11, -24), (19, -17), (-1, -14), (8, -16), (16, -9), (5, -8), (24, -8)] { p.move(to: pt(x, y)); p.addLine(to: pt(x + 2.4, y - 4)) } } }
            blob(c) { p in p.move(to: pt(-10, -20)); p.addCurve(to: pt(-31, -6), control1: pt(-20, -20), control2: pt(-24, -10)); p.addCurve(to: pt(-6, 0), control1: pt(-27, 0), control2: pt(-16, 1)); p.addCurve(to: pt(-10, -20), control1: pt(-1, -6), control2: pt(-3, -17)) }
            oval(-9.4, -18, 3.4, 3.6, c); b.circle(-31, -7, 2.2, ink); eye(-19, -11.4, 1.8)
            BackdropPainter.leaf(b, 9, -31, 14, 0.4, 0, style); oval(20, -22, 3.6, 3.6, (.hex(0xF07A6A), .hex(0xDC3F36), .hex(0x9E2A22)))
        case .raccoon:
            let c: Shades = (.hex(0xC3C9D0), .hex(0x8C939C), .hex(0x555C66)), dark = CGColor.hex(0x24303C)
            let tail = shape { p in p.move(to: pt(9, -4)); p.addCurve(to: pt(31, -31), control1: pt(28, 2), control2: pt(36, -14)); p.addCurve(to: pt(22, -26), control1: pt(28, -36), control2: pt(21, -33)); p.addCurve(to: pt(9, -13), control1: pt(24, -15), control2: pt(18, -12)); p.closeSubpath() }
            b.solid(tail, c, style)
            b.isolated { b.ctx.addPath(tail); b.ctx.clip(); line(dark, 4) { p in for (x, y, dx, dy) in [(16.0, -14.0, 3.0, 16.0), (20, -15, 14, 8), (20, -23, 16, 0), (21, -30, 14, -6)] { p.move(to: pt(x, y)); p.addLine(to: pt(x + dx, y + dy)) } } }
            blob(c) { p in p.move(to: pt(-13, 1)); p.addCurve(to: pt(0, -27), control1: pt(-15, -14), control2: pt(-10, -27)); p.addCurve(to: pt(13, 1), control1: pt(10, -27), control2: pt(16, -14)) }
            b.oval(-1.4, -8, 7, 8.4, .hex(0xEDEFF2))
            for x in [-7.0, 6] { b.oval(x, -0.4, 4.4, 2.2, dark) }
            for d in [-1.0, 1] { oval(-3 + d * 11, -43, 4.6, 5, c); b.circle(-3 + d * 11, -42.4, 2.3, dark) }
            blob(c) { p in p.move(to: pt(-3, -46)); p.addCurve(to: pt(14, -31), control1: pt(9, -46), control2: pt(14, -39)); p.addCurve(to: pt(-3, -20), control1: pt(9, -25), control2: pt(4, -20)); p.addCurve(to: pt(-20, -31), control1: pt(-10, -20), control2: pt(-15, -25)); p.addCurve(to: pt(-3, -46), control1: pt(-20, -39), control2: pt(-15, -46)) }
            b.oval(-4, -25.6, 6.4, 4.8, .hex(0xEDEFF2))
            for d in [-1.0, 1] { b.isolated { b.ctx.translateBy(x: -3.4 + d * 7, y: -32.6); b.ctx.rotate(by: d * 0.35); b.oval(0, 0, 6, 4.2, dark) }; b.circle(-3.8 + d * 6, -33, 2, white); b.circle(-4.2 + d * 6, -33, 1.2, ink) }
            b.oval(-4.4, -27.4, 2.2, 1.6, ink); line(dark, 0.9) { p in p.move(to: pt(-7, -23.6)); p.addQuadCurve(to: pt(-1.6, -23.6), control: pt(-4.4, -21.8)) }
        case .goldenAcorn:
            blob(gold) { p in p.move(to: pt(-14, -25)); p.addCurve(to: pt(0, 1), control1: pt(-15, -10), control2: pt(-6, -3)); p.addCurve(to: pt(14, -25), control1: pt(6, -3), control2: pt(15, -10)) }
            blob((.hex(0xE3B56C), .hex(0xA8743C), .hex(0x6E4A25))) { p in p.move(to: pt(-17.5, -24)); p.addCurve(to: pt(17.5, -24), control1: pt(-16, -44), control2: pt(16, -44)); p.addQuadCurve(to: pt(-17.5, -24), control: pt(0, -19)) }
            fine { line(.hex(0x6E4A25, 0.7), 0.9) { p in for i in -3...3 { let x = Double(i) * 4.6; p.move(to: pt(x, -22.4)); p.addLine(to: pt(x * 0.6 + 4, -37)); p.move(to: pt(x, -22.4)); p.addLine(to: pt(x * 0.6 - 4, -37)) } }; line(.hex(0xFFFFFF, 0.8), 2) { p in p.move(to: pt(-8.6, -19)); p.addQuadCurve(to: pt(-6, -10), control: pt(-8.4, -13)) } }
            line(.hex(0x6E4A25), 3) { p in p.move(to: pt(0, -38)); p.addQuadCurve(to: pt(5, -46), control: pt(0, -43)) }
        }
    }
}
