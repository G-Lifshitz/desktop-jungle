import CoreGraphics
import Foundation

/// The squirrel that lives in the forest; other sceneries send their own animal
/// through the same moves. Drawn facing left, standing on (0,0).
enum Squirrel {
    static let peekDuration: TimeInterval = 5

    /// Pops up from behind the icon, looks around, eats an acorn, ducks away.
    static func peek(_ b: Brush, _ plant: Plant, _ style: ArtStyle, _ scene: Scene, t: Double) {
        // Ears and eyes first, a cautious pause, then all the way up.
        let up = popOut(t / 0.07) * 0.72 + (t < 0.24 ? 0 : popOut((t - 0.24) / 0.08) * 0.28)
        let rise = up * (1 - easeOut((t - 0.9) / 0.07))
        guard rise > 0.01 else { return }
        let looksBack = (0.13..<0.2).contains(t) || (0.8..<0.88).contains(t)
        let eating = (0.38..<0.78).contains(t)
        let blink = [0.1, 0.34, 0.57, 0.83].contains { (0..<0.022).contains(t - $0) }

        b.isolated {
            // Our layer is in front of the real icon, so hide what's "behind" it.
            let s = plant.shape
            b.ctx.addPath(shape { p in
                p.move(to: pt(-60, -60)); p.addLine(to: pt(124, -60)); p.addLine(to: pt(124, s.edge(s.right) + 2))
                for x in stride(from: s.right, through: s.left, by: -1) { p.addLine(to: pt(x, s.edge(x) + 2)) }
                p.addLine(to: pt(-60, s.edge(s.left) + 2)); p.closeSubpath()
            })
            b.ctx.clip()
            b.ctx.translateBy(x: plant.squirrel.x, y: plant.squirrel.y + 3 + (1 - rise) * 33)
            if plant.squirrel.facesRight != looksBack { b.ctx.scaleBy(x: -1, y: 1) }
            switch scene {
            case .desert: DesertPainter.meerkat(b, style, blink: blink, sway: eating ? sin(t * 30) * 0.12 : 0)
            case .ocean, .summer: OceanPainter.crab(b, style, blink: blink, snap: eating ? 0.5 + 0.5 * sin(t * 90) : 0)
            case .snow: SeasonPainter.penguin(b, style, blink: blink, flap: eating ? abs(sin(t * 60)) : 0)
            case .spring: SeasonPainter.rabbit(b, style, blink: blink, nibble: eating ? sin(t * 150) : 0)
            case .jungle: TropicPainter.monkey(b, style, blink: blink, chew: eating ? sin(t * 110) : 0, flick: sin(t * 40) * 0.08)
            case .forest, .autumn: sitting(b, style, nibble: eating ? sin(t * 150) : 0, flick: sin(t * 40) * 0.06, blink: blink)
            }
        }
    }

    /// Bolts out sideways when its jungle is cleared.
    static func leap(_ b: Brush, _ plant: Plant, _ style: ArtStyle, _ scene: Scene, t: Double) {
        let q = (t - 0.05) / 0.42
        guard q > 0, q < 1 else { return }
        let dir: Double = plant.squirrel.x > 32 ? 1 : -1
        let start = plant.squirrel, travel = (dir > 0 ? 100 : -36) - start.x
        b.isolated {
            b.ctx.setAlpha(1 - clamp((q - 0.8) / 0.2))
            b.ctx.translateBy(x: start.x + travel * q, y: start.y - 4 - 78 * q + 118 * q * q)
            b.ctx.rotate(by: dir * (-0.6 + 1.4 * q))
            if dir > 0 { b.ctx.scaleBy(x: -1, y: 1) }
            animal(b, style, scene, .run)
        }
    }

    /// The scenery's animal standing on (0,0), looking left.
    static func animal(_ b: Brush, _ style: ArtStyle, _ scene: Scene, _ pose: PerchPainter.Pose) {
        let fast = pose == .run || pose == .step, gathered = pose == .step, shut = pose == .blink, look = pose == .up ? 1.0 : 0
        let bite = pose == .eat ? 1.0 : pose == .chew ? -1 : 0
        switch scene {
        case .desert:
            if fast { DesertPainter.runningMeerkat(b, style, gathered: gathered) } else { DesertPainter.meerkat(b, style, blink: shut, sway: look * 0.35 + bite * 0.13) }
        case .ocean, .summer: OceanPainter.crab(b, style, blink: shut, snap: fast ? 1 : bite == 0 ? 0 : 0.7 + 0.3 * bite, step: pose == .run ? 1 : gathered ? -1 : 0, look: look)
        case .snow: SeasonPainter.penguin(b, style, blink: shut, flap: fast ? 0.7 : bite == 0 ? 0 : 0.6 + 0.4 * bite, step: pose == .run ? 1 : gathered ? -1 : 0, look: look)
        case .spring:
            if fast { SeasonPainter.runningRabbit(b, style, gathered: gathered) } else { SeasonPainter.rabbit(b, style, blink: shut, nibble: bite * 2, look: look) }
        case .jungle:
            if fast { TropicPainter.runningMonkey(b, style, gathered: gathered) } else { TropicPainter.monkey(b, style, blink: shut, chew: bite * 2, look: look) }
        case .forest, .autumn:
            if fast { b.isolated { b.ctx.translateBy(x: 0, y: -6); running(b, style, gathered: gathered) } } else { sitting(b, style, nibble: bite * 2, flick: bite * 0.03, blink: shut, look: look) }
        }
    }

    // MARK: Drawing

    private struct Fur {
        let dark: CGColor, main: CGColor, light: CGColor, belly: CGColor, ink: CGColor
        init(_ style: ArtStyle) {
            switch style {
            case .botanical: (dark, main, light) = (.hex(0x7A3B17), .hex(0xB9622B), .hex(0xE0924E))
            case .paper, .pixel: (dark, main, light) = (.hex(0x8A4B22), .hex(0xC96F33), .hex(0xF0A560))
            }
            belly = .hex(0xFFF0DA); ink = .hex(0x24160F)
        }
    }

    private static func part(_ b: Brush, _ style: ArtStyle, _ path: CGPath, _ fur: Fur) {
        b.shadow(style != .pixel, blur: 1.6, drop: 0.8, alpha: 0.4)
        b.fill(path, fur.main)
        b.shadow(false)
        if style == .botanical {
            let r = path.boundingBox
            b.fill(path, [(0, fur.light), (0.5, fur.main), (1, fur.dark)], from: pt(r.minX, r.minY), to: pt(r.midX, r.maxY))
        }
    }

    private static func tail(_ b: Brush, _ style: ArtStyle, _ fur: Fur) {
        part(b, style, shape { p in
            p.move(to: pt(4, 2)); p.addCurve(to: pt(12, -20), control1: pt(17, 1), control2: pt(17, -10))
            p.addCurve(to: pt(18, -31), control1: pt(8, -27), control2: pt(11, -34))
            p.addCurve(to: pt(23, -9), control1: pt(27, -29), control2: pt(27, -17))
            p.addCurve(to: pt(4, 6), control1: pt(20, 2), control2: pt(13, 7)); p.closeSubpath()
        }, fur)
        let stripe = shape { p in
            p.move(to: pt(12, 0)); p.addCurve(to: pt(18, -20), control1: pt(20, -5), control2: pt(21, -12))
            p.addCurve(to: pt(18, -27), control1: pt(16, -24), control2: pt(16, -27))
        }
        b.stroke(stripe, fur.light, style == .pixel ? 2.4 : 2)
        guard style == .botanical else { return }
        // Loose hairs round the outside.
        b.stroke(shape { p in
            for i in 0..<13 {
                let a = -2.1 + Double(i) / 12 * 2.9
                let x = 17 + cos(a) * 8, y = -17 + sin(a) * 14
                p.move(to: pt(x, y)); p.addLine(to: pt(x + cos(a) * 2.2, y + sin(a) * 2.2 - 0.6))
            }
        }, fur.dark, 0.6)
    }

    private static func head(_ b: Brush, _ style: ArtStyle, _ fur: Fur, blink: Bool) {
        for (x, lean) in [(2.6, 1.2), (-3.4, -0.8)] {   // ears with tufts
            part(b, style, shape { p in
                p.move(to: pt(x - 2.4, -4)); p.addQuadCurve(to: pt(x + lean, -13), control: pt(x - 2.4, -9))
                p.addQuadCurve(to: pt(x + 2.4, -4), control: pt(x + 2.8, -9)); p.closeSubpath()
            }, fur)
        }
        part(b, style, shape { p in
            p.move(to: pt(6.5, 0)); p.addCurve(to: pt(-1, -7), control1: pt(6.5, -4.5), control2: pt(3.4, -7))
            p.addCurve(to: pt(-9, 0.6), control1: pt(-5, -7), control2: pt(-7, -3))
            p.addCurve(to: pt(-4, 5), control1: pt(-9.6, 3), control2: pt(-7, 4.6))
            p.addCurve(to: pt(6.5, 0), control1: pt(1, 6.4), control2: pt(6.5, 5)); p.closeSubpath()
        }, fur)
        b.oval(-5, 2.6, 3.3, 2.1, fur.belly)
        b.circle(-9, 0.7, style == .pixel ? 1.3 : 0.95, fur.ink)
        if blink {
            b.stroke(shape { p in p.move(to: pt(-4.4, -1.4)); p.addQuadCurve(to: pt(-1.2, -1.4), control: pt(-2.8, -0.2)) }, fur.ink, 0.8)
        } else {
            b.circle(-2.8, -1.6, style == .pixel ? 2.2 : 1.75, fur.ink)
            if style != .pixel { b.circle(-3.4, -2.2, 0.6, .hex(0xFFFFFF)) }
        }
        if style != .pixel {
            b.stroke(shape { p in
                for d in [-0.7, 0.3, 1.3] { p.move(to: pt(-6, 2)); p.addLine(to: pt(-11.5, 2 + d * 1.8)) }
            }, .hex(0xFFFFFF, 0.6), 0.3)
        }
    }

    private static func sitting(_ b: Brush, _ style: ArtStyle, nibble: Double, flick: Double, blink: Bool, look: Double = 0) {
        let fur = Fur(style)
        b.isolated { b.ctx.rotate(by: flick); tail(b, style, fur) }
        part(b, style, shape { $0.addEllipse(in: CGRect(x: -7, y: -16, width: 15, height: 22)) }, fur)
        b.oval(-3, -5, 3.8, 7.5, fur.belly)
        b.isolated {
            b.ctx.translateBy(x: -1.5, y: -20 + nibble * 0.35); b.ctx.rotate(by: look * 0.4)
            head(b, style, fur, blink: blink)
        }
        // Acorn, held up to the mouth.
        let ay = -11.5 + nibble * 0.25
        b.oval(-9, ay + 0.6, 2.3, 2.9, .hex(0xD9A04A))
        b.fill(shape { p in
            p.move(to: pt(-12, ay - 0.8)); p.addQuadCurve(to: pt(-6, ay - 0.8), control: pt(-9, ay - 5)); p.closeSubpath()
        }, .hex(0x6E4A25))
        b.stroke(shape { p in
            p.move(to: pt(-2.5, -9.5)); p.addQuadCurve(to: pt(-7.6, ay + 1.2), control: pt(-5.5, -7.5))
        }, fur.dark, 2.2)
    }

    private static func running(_ b: Brush, _ style: ArtStyle, gathered: Bool) {
        let fur = Fur(style)
        b.isolated { b.ctx.translateBy(x: 6, y: 0); b.ctx.rotate(by: 0.5); b.ctx.scaleBy(x: 0.9, y: 0.9); tail(b, style, fur) }
        for (x, dx) in gathered ? [(-7.0, 3.0), (-4, 5), (8, -5), (5, -4)] : [(-7.0, -7.0), (-4, -7.5), (8, 7), (5, 8)] {   // legs under it or flung out
            b.stroke(shape { p in p.move(to: pt(x, 2)); p.addQuadCurve(to: pt(x + dx, 6), control: pt(x + dx * 0.3, 7)) }, fur.dark, 2.2)
        }
        part(b, style, shape { $0.addEllipse(in: CGRect(x: -11, y: -5.5, width: 23, height: 11)) }, fur)
        b.oval(-1, 3, 8, 2, fur.belly)
        b.isolated { b.ctx.translateBy(x: -13, y: -4); head(b, style, fur, blink: false) }
    }
}
