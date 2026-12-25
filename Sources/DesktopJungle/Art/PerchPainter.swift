import CoreGraphics
import Foundation

/// Draws what gathers along the top edge of a window, and the animal that runs there.
enum PerchPainter {
    /// Room above and below the edge.
    static let above = 30.0, below = 14.0
    static let runnerSize = CGSize(width: 72, height: 52)

    /// `level` is how much has gathered, 0 to 1. More of it only adds; nothing moves about.
    static func strip(_ scene: Scene, width: Double, level: Double, seed: UInt32, style: ArtStyle, scale: Double) -> CGImage? {
        PixelArt.draw(width: width, height: above + below, origin: 0, style: style, scale: scale) { b in
            b.ctx.translateBy(x: 0, y: above)
            var r = SeededRandom(seed)
            let p1 = r.next(0, 6), p2 = r.next(0, 6)
            /// Fixed places, about `gap` apart; each fills up at its own level.
            func places(_ gap: Double, from: Double = 0, _ body: (_ x: Double, _ grown: Double, _ r: inout SeededRandom) -> Void) {
                for i in 0..<max(1, Int(width / gap)) {
                    var own = SeededRandom(seed ^ UInt32(truncatingIfNeeded: i * 7919 + Int(gap * 31)))
                    let x = (Double(i) + own.next(0.15, 0.85)) * gap, start = own.next(from, 0.92)
                    if level > start, x > 8, x < width - 8 { body(x, clamp((level - start) * 5), &own) }
                }
            }
            func layer(_ high: Double, _ drip: Double) -> CGPath {
                let xs = Array(stride(from: 1.0, through: width - 1, by: 2))
                func settle(_ x: Double) -> Double { clamp(min(x, width - x) / 14).squareRoot() * level }
                return shape { p in
                    for (i, x) in xs.enumerated() { p.begin(i == 0, pt(x, 0.5 - high * settle(x) * (0.55 + 0.27 * sin(x * 0.045 + p1) + 0.18 * sin(x * 0.11 + p2)))) }
                    for x in xs.reversed() { p.addLine(to: pt(x, 0.5 + drip * settle(x) * (0.25 + pow(0.5 + 0.5 * sin(x * 0.19 + p2), 2) * (0.5 + 0.25 * sin(x * 0.043 + p1))))) }
                    p.closeSubpath()
                }
            }
            switch scene {
            case .snow:
                SnowPainter.snow(b, layer(12, 6), top: -12, bottom: 5, style)
                places(34, from: 0.6) { x, q, r in
                    let long = r.next(5, 11) * q
                    b.solid(shape { p in p.move(to: pt(x - 1.8, 1)); p.addLine(to: pt(x + 1.8, 1)); p.addLine(to: pt(x, 1 + long)); p.closeSubpath() }, (.hex(0xF0FAFF), .hex(0xB0D8F4), .hex(0x78B0DE)), style)
                }
            case .desert, .summer:
                b.solid(layer(8, 2.5), DesertPainter.sand, style)
                places(190, from: 0.35) { x, q, r in
                    if scene == .summer { r.chance(0.5) ? SummerPainter.shell(b, x, -3, 4 * q, style) : OceanPainter.starfish(b, x, -4, 6 * q, style) }
                    else if r.chance(0.65) { DesertPainter.cactus(b, x, -1, r.next(15, 24) * q, style, arms: 1, flower: r.chance(0.4)) }
                    else { DesertPainter.barrel(b, x, -2, 5 * q, style) }
                }
            case .ocean:
                b.solid(layer(6, 2.5), OceanPainter.sand, style)
                places(105, from: 0.1) { x, q, r in
                    let c: Shades = r.pick([(.hex(0xFFB3C4), .hex(0xF0759C), .hex(0xB53E6E)), (.hex(0xFFC489), .hex(0xF08A3C), .hex(0xB8501F)), (.hex(0xD9C2FF), .hex(0xA58BE0), .hex(0x6A4FB0))])
                    switch Int(r.next(0, 4)) {
                    case 0: OceanPainter.branch(b, x, 0, r.next(18, 27) * q, c, style, seed: seed &+ UInt32(x))
                    case 1: OceanPainter.tubes(b, x, 0, r.next(12, 18) * q, c, style)
                    case 2: OceanPainter.weed(b, x, 1, r.next(18, 27) * q, style, seed: seed &+ UInt32(x))
                    default: OceanPainter.starfish(b, x, -4, 6 * q, style)
                    }
                }
            case .jungle:
                places(7) { x, q, r in b.circle(x, 0.5, r.next(2, 4.4) * q, .hex(0x2C6E3F)) }
                places(9) { x, q, r in b.circle(x, -1.4, r.next(1.6, 3.4) * q, r.pick([.hex(0x5FA845), .hex(0x3F9A50), .hex(0x8CC84B)])) }
                places(12, from: 0.2) { x, q, r in
                    let h = r.next(5, 13) * q, lean = r.next(-4, 4)
                    b.stroke(shape { p in p.move(to: pt(x, 0)); p.addQuadCurve(to: pt(x + lean, -h), control: pt(x, -h * 0.5)) }, r.pick([.hex(0x2F8F4E), .hex(0x5FA845)]), style == .pixel ? 2 : 1.4)
                }
                places(58, from: 0.35) { x, q, r in   // hanging over the edge
                    let long = r.next(7, 12) * q, lean = r.next(-3, 3)
                    b.stroke(shape { p in p.move(to: pt(x, 0)); p.addQuadCurve(to: pt(x + lean, long), control: pt(x - lean, long * 0.5)) }, .hex(0x1F6B45), style == .pixel ? 2 : 1.2)
                    for k in 1...3 { BackdropPainter.leafBlade(b, x + lean * Double(k) / 3, long * Double(k) / 3, 5 * q, k % 2 == 0 ? 0.5 : 2.6, style, tone: k % 3) }
                }
                places(120, from: 0.45) { x, q, r in BackdropPainter.fern(b, x, 1, r.next(20, 27) * q, 5, style) }
                places(150, from: 0.4) { x, q, r in
                    for (d, h, tone) in [(-5.0, 20.0, 2), (6, 22, 1), (0, 27, 0)] { TropicPainter.monstera(b, x + d * 0.4, 1, h * q, lean: d / 9, style, tone: tone) }
                }
                places(90, from: 0.6) { x, q, r in BackdropPainter.blossom(b, x, -3, 4.6 * q, 0, style) }
            case .forest:
                places(8) { x, q, r in b.circle(x, 0.5, r.next(1.8, 3.6) * q, r.pick([.hex(0x4C7A38), .hex(0x2C6E3F)])) }
                places(5) { x, q, r in ForestPainter.needles(b, x, -r.next(0, 3) * q, r.next(4, 8) * q, &r, style) }
                places(82, from: 0.2) { x, q, r in ForestPainter.cone(b, x, -4, 9 * q, r.pick([1.2, -1.2]), style) }
                places(130, from: 0.4) { x, q, r in ForestPainter.pine(b, x, 1, r.next(20, 28) * q, style, tone: r.chance(0.4) ? 1 : 0) }
                places(150, from: 0.55) { x, q, _ in PlantPainter.mushroom(b, Plant.Mushroom(x: x, height: 9, size: 5.5, lean: 1), q, style, base: 0) }
            case .spring:
                places(8) { x, q, r in
                    let h = r.next(3, 8) * q, lean = r.next(-2.5, 2.5)
                    b.stroke(shape { p in p.move(to: pt(x, 1)); p.addQuadCurve(to: pt(x + lean, -h), control: pt(x, -h * 0.5)) }, r.pick([.hex(0x8CC84B), .hex(0x5FA845)]), style == .pixel ? 2 : 1.4)
                }
                places(24) { x, q, r in b.oval(x, r.next(-1, 2), 3 * q, 1.7 * q, .hex(0xF8A8C4)) }
                places(46, from: 0.2) { x, q, r in BackdropPainter.blossom(b, x, -r.next(2, 5), r.next(3.4, 5.2) * q, r.pick([0, 0, 1, 2]), style) }
            case .autumn:
                places(15) { x, q, r in BackdropPainter.leaf(b, x, -r.next(0, 2), r.next(9, 13) * q, r.next(-0.5, 0.5) + (r.chance(0.5) ? .pi : 0), Int(r.next(0, 4)), style) }
                places(19, from: 0.4) { x, q, r in BackdropPainter.leaf(b, x, -r.next(3, 7), r.next(9, 13) * q, r.next(-0.8, 0.8) + (r.chance(0.5) ? .pi : 0), Int(r.next(0, 4)), style) }
                places(260, from: 0.6) { x, q, _ in BackdropPainter.pumpkin(b, x, 1, 8.5 * q, style) }
            }
        }
    }

    /// `run` and `step` are the two halves of a stride, `eat` and `chew` of a bite.
    enum Pose: CaseIterable { case run, step, stop, blink, up, eat, chew }

    /// How it gets about: points a second, the height and length of a hop, and how far it leans.
    static func gait(_ scene: Scene) -> (speed: Double, hop: Double, stride: Double, sway: Double) {
        switch scene {
        case .forest, .autumn: return (210, 9, 52, 0.09)
        case .jungle: return (190, 13, 62, 0.09)
        case .spring: return (170, 15, 58, 0.09)
        case .desert: return (150, 4, 26, 0.09)
        case .ocean, .summer: return (95, 1.5, 12, 0.05)
        case .snow: return (75, 1.5, 17, 0.13)
        }
    }

    /// Which half of the stride it's in after going this many strides.
    static func pose(_ scene: Scene, strides q: Double) -> Pose {
        let part = q - q.rounded(.down)
        switch scene {
        case .ocean, .summer, .snow: return part < 0.5 ? .run : .step   // one foot, then the other
        default: return part > 0.12 && part < 0.72 ? .run : .step   // stretched while it's in the air
        }
    }

    /// Faces left, feet in the middle of the bottom edge.
    static func runner(_ scene: Scene, _ pose: Pose, style: ArtStyle, scale: Double) -> CGImage? {
        PixelArt.draw(width: runnerSize.width, height: runnerSize.height, origin: 0, style: style, scale: scale) { b in
            b.ctx.translateBy(x: runnerSize.width / 2, y: runnerSize.height - 5)
            Squirrel.animal(b, style, scene, pose)
        }
    }
}
