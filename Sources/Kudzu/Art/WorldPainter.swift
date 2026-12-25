import CoreGraphics
import Foundation

/// The moon, the night's lights and creatures, the volcano, and cobwebs.
enum WorldPainter {
    /// Colours a finished picture without touching what's see-through.
    static func tint(_ image: CGImage?, _ colors: [CGColor]) -> CGImage? {
        guard !colors.isEmpty, let image, let b = Brush(width: Double(image.width), height: Double(image.height), scale: 1) else { return image }
        let all = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        b.draw(image, x: 0, y: 0, width: all.width, height: all.height)
        b.ctx.setBlendMode(.sourceAtop)
        for c in colors { b.fill(CGPath(rect: all, transform: nil), c) }
        return b.image
    }

    static func tints(_ world: World, _ scene: Scene) -> [CGColor] {
        var list: [CGColor] = []
        if world.thirsty { list.append(scene == .ocean ? .rgb(240, 236, 226, 0.5) : scene == .snow ? .rgb(150, 165, 185, 0.3) : .rgb(176, 138, 70, 0.42)) }
        else if world.hot, scene != .snow { list.append(.rgb(226, 120, 40, 0.14)) }
        switch world.light {
        case .day: break
        case .dawn: list.append(.rgb(255, 150, 130, 0.15))
        case .dusk: list.append(.rgb(130, 45, 95, 0.24))
        case .night: list.append(.rgb(10, 18, 62, 0.52))
        }
        return list
    }

    /// What glows up from the ground, bottom first. nil by day.
    static func sky(_ world: World, _ scene: Scene) -> [CGColor]? {
        switch world.light {
        case .day: return world.hot && scene == .desert ? [.rgb(222, 160, 84, 0.42), .rgb(222, 160, 84, 0)] : nil
        case .dawn: return [.rgb(255, 168, 120, 0.34), .rgb(255, 150, 170, 0.14), .rgb(255, 150, 170, 0)]
        case .dusk: return [.rgb(255, 120, 60, 0.36), .rgb(150, 60, 140, 0.18), .rgb(90, 40, 130, 0)]
        case .night: return [.rgb(8, 14, 54, 0.5), .rgb(8, 14, 54, 0.22), .rgb(8, 14, 54, 0.06)]
        }
    }

    /// 72 points square. `phase` as in `World.moonPhase`.
    static func moon(phase: Double, south: Bool, style: ArtStyle, scale: Double) -> CGImage? {
        PixelArt.draw(width: 72, height: 72, origin: 0, style: style, scale: scale) { b in
            let r = 20.0
            b.ctx.translateBy(x: 36, y: 36)
            if south { b.ctx.scaleBy(x: -1, y: 1) }
            if style != .pixel { for i in 0..<10 { b.circle(0, 0, 34 - Double(i) * 1.4, .rgb(255, 246, 214, 0.018)) } }
            b.circle(0, 0, r, .rgb(60, 70, 110, 0.55))
            // The lit side is right while it grows, left while it shrinks. The edge between is half an ellipse.
            let grows = phase < 0.5, bulge = -cos(phase * 2 * .pi)
            let lit = shape { p in
                for i in 0...30 { let a = -.pi / 2 + Double(i) / 30 * .pi; p.begin(i == 0, pt((grows ? 1 : -1) * r * cos(a), r * sin(a))) }
                for i in (0...30).reversed() { let a = -.pi / 2 + Double(i) / 30 * .pi; p.addLine(to: pt((grows ? -1 : 1) * bulge * r * cos(a), r * sin(a))) }
                p.closeSubpath()
            }
            b.fill(lit, .hex(0xFFF6E6))
            b.isolated {
                b.ctx.addPath(lit); b.ctx.clip()
                for (x, y, s) in [(-7.0, -6.0, 4.5), (5, 3, 6), (-4, 9, 3), (9, -9, 2.6)] { b.circle(x, y, s, .hex(0xEADFC4)) }
            }
        }
    }

    /// Feet on (24, 44) of a 48 by 46 picture.
    static func owl(asleep: Bool, style: ArtStyle, scale: Double) -> CGImage? {
        PixelArt.draw(width: 48, height: 46, origin: 0, style: style, scale: scale) { b in
            b.ctx.translateBy(x: 24, y: 42)
            let coat: Shades = (.hex(0xB07A4A), .hex(0x7A4E2A), .hex(0x4A2C16))
            for d in [-1.0, 1] { b.solid(shape { p in p.move(to: pt(d * 10, -25)); p.addLine(to: pt(d * 9.5, -34)); p.addLine(to: pt(d * 3, -29)); p.closeSubpath() }, coat, style) }
            b.solid(shape { p in
                p.move(to: pt(0, 1)); p.addCurve(to: pt(-11, -20), control1: pt(-10, 1), control2: pt(-13, -8)); p.addCurve(to: pt(11, -20), control1: pt(-10, -34), control2: pt(10, -34))
                p.addCurve(to: pt(0, 1), control1: pt(13, -8), control2: pt(10, 1))
            }, coat, style)
            b.oval(0, -7, 6.4, 7, .hex(0xEAD7A4))
            if style != .pixel { b.stroke(shape { p in for (x, y) in [(-3.0, -10.0), (1, -10), (-1, -6.5), (3, -6.5), (-3, -3), (1, -3)] { p.move(to: pt(x - 1.2, y)); p.addLine(to: pt(x, y + 1.4)); p.addLine(to: pt(x + 1.2, y)) } }, .hex(0x9A6A3A), 0.8) }
            for d in [-1.0, 1] {
                b.circle(d * 4.7, -20.5, 5, .hex(0xEAD7A4))
                if asleep { b.stroke(shape { p in p.move(to: pt(d * 4.7 - 2.8, -20.5)); p.addQuadCurve(to: pt(d * 4.7 + 2.8, -20.5), control: pt(d * 4.7, -18)) }, .hex(0x24160F), 1.1) }
                else { b.circle(d * 4.7, -20.5, 3.7, .hex(0xFFC933)); b.circle(d * 4.7, -20.5, 2, .hex(0x24160F)) }
            }
            b.fill(shape { p in p.move(to: pt(-1.7, -18.5)); p.addLine(to: pt(1.7, -18.5)); p.addLine(to: pt(0, -14.6)); p.closeSubpath() }, .hex(0xF08A3C))
            for d in [-3.0, 3] { b.stroke(shape { p in for k in [-1.4, 0, 1.4] { p.move(to: pt(d, 0)); p.addLine(to: pt(d + k, 2.4)) } }, .hex(0xF08A3C), 1.1) }
        }
    }

    /// Mushrooms that light up the dark. 64 by 48, standing on the bottom.
    static func glowingMushrooms(style: ArtStyle, scale: Double) -> CGImage? {
        guard let out = Brush(width: 64, height: 48, scale: scale) else { return nil }
        for i in 0..<12 { let q = 1 - Double(i) / 12; out.oval(32, 30, 31 * q, 17 * q, .rgb(90, 255, 214, 0.035)) }
        guard let art = PixelArt.draw(width: 64, height: 48, origin: 0, style: style, scale: scale, { b in
            for (x, h, s) in [(29.0, 17.0, 8.0), (41, 10, 5.4), (20, 8, 4.4)] {
                b.fill(shape { p in p.move(to: pt(x - s * 0.24, 48)); p.addLine(to: pt(x - s * 0.18, 48 - h)); p.addLine(to: pt(x + s * 0.18, 48 - h)); p.addLine(to: pt(x + s * 0.24, 48)); p.closeSubpath() }, .hex(0xC8FFF0))
                b.solid(shape { p in
                    p.move(to: pt(x - s, 49 - h)); p.addCurve(to: pt(x + s, 49 - h), control1: pt(x - s, 48 - h - s * 1.3), control2: pt(x + s, 48 - h - s * 1.3)); p.addQuadCurve(to: pt(x - s, 49 - h), control: pt(x, 51 - h))
                }, (.hex(0xBEEBFF), .hex(0x4FE0C8), .hex(0x2C8A78)), style)
                for (dx, dy) in [(-0.4, -0.3), (0.2, -0.6), (0.55, -0.2)] { b.circle(x + dx * s, 48 - h + dy * s, s * 0.13, .hex(0xFFFFFF)) }
            }
        }) else { return out.image }
        out.draw(art, x: 0, y: 0, width: 64, height: 48)
        return out.image
    }

    /// 60 by 84, glowing.
    static func jellyfish(style: ArtStyle, scale: Double) -> CGImage? {
        guard let out = Brush(width: 60, height: 84, scale: scale) else { return nil }
        for i in 0..<12 { out.circle(30, 28, 29 * (1 - Double(i) / 12), .rgb(190, 150, 255, 0.03)) }
        guard let art = PixelArt.draw(width: 60, height: 84, origin: 0, style: style, scale: scale, { b in
            for (i, x) in [19.0, 25, 31, 37, 41].enumerated() {
                let n = [34.0, 46, 40, 48, 32][i]
                b.stroke(shape { p in p.move(to: pt(x, 28)); p.addCurve(to: pt(x, 28 + n), control1: pt(x - 7, 28 + n * 0.35), control2: pt(x + 7, 28 + n * 0.65)) }, .rgb(217, 194, 255, style == .pixel ? 1 : 0.7), style == .pixel ? 2 : 1.6)
            }
            b.solid(shape { p in
                p.move(to: pt(14, 30)); p.addCurve(to: pt(46, 30), control1: pt(13, 6), control2: pt(47, 6))
                for x in stride(from: 46.0, to: 14, by: -8) { p.addQuadCurve(to: pt(x - 8, 30), control: pt(x - 4, 35)) }
                p.closeSubpath()
            }, (.hex(0xF0E4FF), .hex(0xB59BF0), .hex(0x7F63C8)), style)
        }) else { return out.image }
        out.draw(art, x: 0, y: 0, width: 60, height: 84)
        return out.image
    }

    /// 24 points square, wings open.
    static func butterfly(_ kind: Int, style: ArtStyle, scale: Double) -> CGImage? {
        PixelArt.draw(width: 24, height: 24, origin: 0, style: style, scale: scale) { b in
            let c: Shades = [(.hex(0x9FD4FF), .hex(0x3478D8), .hex(0x24408F)), (.hex(0xFFE68A), .hex(0xF08A3C), .hex(0xB8501F)), (.hex(0xFFD9E6), .hex(0xF0759C), .hex(0xB53E6E))][kind % 3]
            for d in [-1.0, 1] {
                for (y, w, h) in [(8.0, 9.0, 9.0), (15.5, 7, 7)] { b.solid(CGPath(ellipseIn: CGRect(x: 12 + (d > 0 ? 0.6 : -w - 0.6), y: y - h / 2, width: w, height: h), transform: nil), c, style) }
                if style != .pixel { b.circle(12 + d * 6, 7.6, 1.5, .hex(0xFFFFFF, 0.8)) }
            }
            b.oval(12, 12, 1.1, 6.4, .hex(0x24160F))
        }
    }

    /// 170 by 104. Awake, it shows its fire.
    static func volcano(_ b: Brush, awake: Bool, _ style: ArtStyle) {
        b.solid(shape { p in
            p.move(to: pt(0, 104)); p.addCurve(to: pt(64, 26), control1: pt(34, 92), control2: pt(52, 50)); p.addQuadCurve(to: pt(106, 26), control: pt(85, 34))
            p.addCurve(to: pt(170, 104), control1: pt(118, 50), control2: pt(136, 92)); p.closeSubpath()
        }, (.hex(0x7A8C78), .hex(0x4A5F56), .hex(0x2B4038)), style)
        b.oval(85, 27, 20, 5, awake ? .hex(0xFFC933) : .hex(0x2B3A34))
        guard awake else { return }
        for (x, n, w) in [(76.0, 44.0, 5.0), (91, 58, 6), (101, 30, 4)] {
            b.stroke(shape { p in p.move(to: pt(x, 28)); p.addCurve(to: pt(x + (x - 85) * 0.9, 28 + n), control1: pt(x - 4, 28 + n * 0.3), control2: pt(x + 6, 28 + n * 0.6)) }, .hex(0xE2513B), w)
            b.stroke(shape { p in p.move(to: pt(x, 28)); p.addCurve(to: pt(x + (x - 85) * 0.7, 28 + n * 0.8), control1: pt(x - 4, 28 + n * 0.3), control2: pt(x + 6, 28 + n * 0.5)) }, .hex(0xFFC933), w * 0.45)
        }
        if style != .pixel { for i in 0..<10 { b.oval(85, 24, 40 - Double(i) * 3, 20 - Double(i) * 1.5, .rgb(255, 150, 50, 0.04)) } }
    }

    /// A soft puff, 32 points square.
    static func puff(style: ArtStyle, scale: Double) -> CGImage? {
        PixelArt.draw(width: 32, height: 32, origin: 0, style: style, scale: scale) { b in
            for (x, y, r) in [(11.0, 18.0, 8.0), (20, 17, 9), (15, 12, 7)] { b.circle(x, y, r, .hex(0xA8987E, style == .pixel ? 1 : 0.55)) }
        }
    }

    /// A web across a top left corner, `size` points square.
    static func web(size: Double, style: ArtStyle, scale: Double) -> CGImage? {
        guard let b = Brush(size: size, scale: scale) else { return nil }
        func at(_ i: Int, _ q: Double) -> CGPoint { let a = Double(i) / 6 * .pi / 2, n = size * (i % 2 == 0 ? 0.98 : 0.86) * q; return pt(cos(a) * n, sin(a) * n) }
        b.stroke(shape { p in
            for i in 0...6 { p.move(to: .zero); p.addLine(to: at(i, 1)) }
            for q in [0.2, 0.36, 0.52, 0.68, 0.84] { for i in 0..<6 {
                let m = at(i, q * 0.86), n = at(i + 1, q * 0.86)
                p.move(to: at(i, q)); p.addQuadCurve(to: at(i + 1, q), control: middle(m, n))
            } }
        }, .rgb(255, 255, 255, 0.6), style == .botanical ? 0.8 : style == .paper ? 1.3 : 2)
        // Whoever made it.
        let c = at(3, 0.6)
        func leg(_ dx: Double, _ dy: Double) -> CGPoint { pt(c.x + dx, c.y + dy) }
        let sides: [Double] = [-1, 1], legs: [Double] = [-6, -2, 2, 6]
        b.stroke(shape { p in for d in sides { for y in legs { p.move(to: c); p.addQuadCurve(to: leg(d * 8, y), control: leg(d * 5, y - 4)) } } }, .hex(0x24160F), 1)
        b.circle(c.x, c.y, 3.4, .hex(0x24160F)); b.circle(c.x, c.y - 3.6, 2, .hex(0x24160F))
        return b.image
    }

    static func zed(style: ArtStyle, scale: Double) -> CGImage? {
        guard let b = Brush(size: 14, scale: scale) else { return nil }
        let z = shape { p in p.move(to: pt(3, 3)); p.addLine(to: pt(11, 3)); p.addLine(to: pt(3, 11)); p.addLine(to: pt(11, 11)) }
        b.stroke(z, .rgb(20, 28, 60, 0.6), 4); b.stroke(z, .hex(0xFFFFFF), 2)
        return b.image
    }

    /// The scenery's animal, asleep or dressed for a party. Same size as a runner.
    static func animal(_ scene: Scene, asleep: Bool = false, hat: Bool = false, style: ArtStyle, scale: Double) -> CGImage? {
        let w = PerchPainter.runnerSize.width, h = PerchPainter.runnerSize.height + (hat ? 22 : 0)
        return PixelArt.draw(width: w, height: h, origin: 0, style: style, scale: scale) { b in
            b.ctx.translateBy(x: w / 2, y: h - 5)
            Squirrel.animal(b, style, scene, asleep ? .blink : .stop)
            guard hat else { return }
            let (x, y) = { () -> (Double, Double) in
                switch scene { case .ocean, .summer: return (0, -12); case .snow: return (-1, -29); case .spring: return (-6, -25); case .desert: return (0, -27); case .jungle: return (-1, -29); default: return (-2, -27) }
            }()
            b.solid(shape { p in p.move(to: pt(x - 5.5, y)); p.addLine(to: pt(x + 0.5, y - 14)); p.addLine(to: pt(x + 5.5, y)); p.closeSubpath() }, (.hex(0xFF9DB8), .hex(0xF0759C), .hex(0xB53E6E)), style)
            b.stroke(shape { p in p.move(to: pt(x - 3.4, y - 4)); p.addLine(to: pt(x + 3.6, y - 6)) }, .hex(0xFFC933), 1.6)
            b.circle(x + 0.5, y - 14, 2.4, .hex(0xFFC933))
        }
    }
}
