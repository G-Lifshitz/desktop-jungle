import CoreGraphics
import Foundation

/// Where everything will grow on one icon. All the randomness happens here, once,
/// so a plant only ever gets bigger; it never rearranges itself.
final class Plant {
    struct Speck { let x, y, size, alpha: Double }
    struct Fluff { let x, y, w, h: Double }
    struct Moss { let x, y, size, delay, tone: Double }
    struct Sprout { let x, y, height, lean: Double }
    struct Leaf { let at, x, y, angle, length, tone: Double; let ivy: Bool }
    struct Vine {
        let p: [CGPoint]; let width, delay: Double; var leaves: [Leaf]
        func point(_ t: Double) -> CGPoint { Vine.bezier(p, t) }
        static func bezier(_ p: [CGPoint], _ t: Double) -> CGPoint {
            let u = 1 - t, a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t
            return pt(a * p[0].x + b * p[1].x + c * p[2].x + d * p[3].x, a * p[0].y + b * p[1].y + c * p[2].y + d * p[3].y)
        }
    }
    struct Mushroom { let x, height, size, lean: Double }
    struct Flower { let x, y, size, turn, delay: Double; let color, petals: Int }
    struct Petal { let x, y, vx, vy, size, turn, spin: Double; let color: Int }
    struct Web { let x, y, size, direction: Double; let rays: [Double] }
    struct SquirrelSpot { let x, y: Double; let facesRight: Bool }

    let seed: UInt32
    let shape: IconShape
    let specks: [Speck], fluff: [Fluff], moss: [Moss], sprouts: [Sprout], vines: [Vine]
    let mushrooms: [Mushroom], flowers: [Flower], petals: [Petal], web: Web, squirrel: SquirrelSpot

    init(seed: UInt32, shape: IconShape) {
        self.seed = seed
        self.shape = shape
        var r = SeededRandom(seed)
        let L = shape.left, R = shape.right, edge = shape.edge
        func jitter(_ n: Double) -> Double { r.next(-n, n) }

        specks = (0..<95).map { _ in Speck(x: r.next(L, R), y: 4 + 58 * pow(r.next(), 1.5), size: r.next(0.35, 1.15), alpha: r.next(0.25, 0.8)) }
        fluff = (0..<7).map { _ in
            let w = r.next(4, 8), x = r.next(L + w, max(L + w, R - w))
            return Fluff(x: x, y: edge(x), w: w, h: r.next(1.4, 2.8))
        }

        // A cushion along the top edge, plus patches lower down.
        var moss: [Moss] = []
        let phase = r.next(0, 50)
        for x in stride(from: L, through: R, by: 1.7) {
            let lump = 0.55 + 0.45 * sin(x * 0.33 + phase) * sin(x * 0.13 + phase * 2)
            moss.append(Moss(x: x + jitter(1), y: edge(x) + r.next(-0.8, 1.6), size: 2.2 + lump * 2.6, delay: r.next(0, 0.45), tone: r.next()))
            if r.chance(0.45) {
                moss.append(Moss(x: x + jitter(1), y: edge(x) + r.next(3, 5 + lump * 7), size: r.next(1.5, 3.1), delay: r.next(0.3, 0.75), tone: r.next()))
            }
        }
        for k in 0..<4 {
            let cx = k < 2 ? r.pick([L + 3, R - 3]) : r.next(L + 8, R - 8), cy = k < 2 ? r.next(30, 52) : r.next(44, 54)
            for _ in 0..<Int(r.next(6, 13)) {
                let a = r.next(0, 2 * .pi), q = r.next().squareRoot() * 7
                moss.append(Moss(x: cx + cos(a) * q, y: cy + sin(a) * q * 0.7, size: r.next(1.4, 3.1), delay: 0.35 + q / 13, tone: r.next()))
            }
        }
        self.moss = moss.sorted { $0.y < $1.y }
        sprouts = (0..<5).map { _ in
            let x = r.next(L + 4, R - 4)
            return Sprout(x: x, y: edge(x), height: r.next(4, 8), lean: jitter(3))
        }

        // Vines are laid out on a 64-wide icon, then mirrored or squeezed to fit.
        let flip = r.chance(0.5)
        func X(_ x: Double) -> Double { L - 1 + (flip ? 64 - x : x) / 64 * (R - L + 2) }
        var vines: [Vine] = []
        func vine(_ raw: [(Double, Double)], width: Double, delay: Double, gap: Double, leaf: Double, chance: Double = 1) {
            guard r.chance(chance) else { return }
            let p = raw.map { pt(X($0.0), $0.1) }
            let path = (0...24).map { Vine.bezier(p, Double($0) / 24) }
            let length = zip(path, path.dropFirst()).reduce(0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) }
            let n = max(3, Int((length / gap).rounded()))
            let leaves = (0..<n).map { i -> Leaf in
                let t = (Double(i) + 0.7) / Double(n)
                let a = Vine.bezier(p, t), b = Vine.bezier(p, min(1, t + 0.02)), c = Vine.bezier(p, max(0, t - 0.02))
                let side: Double = i % 2 == 0 ? -1 : 1
                return Leaf(at: t, x: a.x, y: a.y, angle: atan2(b.y - c.y, b.x - c.x) + side * r.next(0.65, 1.25),
                            length: leaf * r.next(0.78, 1.2) * (1 - t * 0.35), tone: r.next(), ivy: r.chance(0.3))
            }
            vines.append(Vine(p: p, width: width, delay: delay, leaves: leaves))
        }
        let tl = edge(X(14)), tr = edge(X(50))
        vine([(-3 + jitter(2), 67), (-13, 48 + jitter(6)), (9 + jitter(4), 32 + jitter(5)), (1, tl + 1)], width: 2, delay: 0, gap: 6, leaf: 11)
        vine([(1, tl + 1), (12, tl - 11 + jitter(3)), (34, tl + 9 + jitter(3)), (65 + jitter(3), tr - 5)], width: 1.7, delay: 0.3, gap: 6.5, leaf: 10, chance: 0.85)
        vine([(67 + jitter(2), 66), (74, 47 + jitter(6)), (47 + jitter(5), 53 + jitter(4)), (42 + jitter(5), 35 + jitter(4))], width: 1.8, delay: 0.15, gap: 6.5, leaf: 10.5, chance: 0.75)
        vine([(57, tr), (72, tr + 6), (62 + jitter(4), 28), (69 + jitter(3), 42 + jitter(5))], width: 1.2, delay: 0.5, gap: 6, leaf: 8, chance: 0.7)
        vine([(20 + jitter(4), tl + 1), (15, tl + 12), (27 + jitter(3), tl + 17), (21 + jitter(4), tl + 28 + jitter(4))], width: 1.1, delay: 0.55, gap: 6, leaf: 7, chance: 0.6)
        self.vines = vines

        web = Web(x: X(63), y: max(0, tr), size: r.next(25, 31), direction: flip ? 1 : -1,
                  rays: (0..<6).map { Double($0) / 5 * 1.5 + 0.03 + jitter(0.05) })

        var mushrooms: [Mushroom] = []
        if r.chance(0.55) {
            let spot = r.next(8, 54)
            mushrooms.append(Mushroom(x: X(spot), height: r.next(11, 15), size: r.next(6.5, 8.5), lean: jitter(2)))
            if r.chance(0.65) {
                mushrooms.append(Mushroom(x: X(spot + (spot > 32 ? -1 : 1) * r.next(8, 10)), height: r.next(6, 9), size: r.next(4, 5.5), lean: jitter(2)))
            }
        }
        self.mushrooms = mushrooms

        var flowers: [Flower] = []
        // A handful, spread evenly along the vines: enough to notice, not a bouquet.
        let leaves = vines.flatMap(\.leaves)
        for i in 0..<5 {
            let leaf = leaves[min(leaves.count - 1, Int((Double(i) + r.next()) / 5 * Double(leaves.count)))]
            flowers.append(Flower(x: leaf.x + jitter(2), y: leaf.y + jitter(2), size: r.next(4.2, 8), turn: r.next(0, 2 * .pi), delay: r.next(0, 0.28), color: r.pick([0, 1, 2, 3]), petals: r.pick([5, 5, 6])))
        }
        for _ in 0..<2 {
            let x = r.next(L, R)
            flowers.append(Flower(x: x, y: r.next(edge(x), 58), size: r.next(3.5, 6.5), turn: r.next(0, 2 * .pi), delay: r.next(0, 0.3), color: r.pick([0, 1, 2, 3]), petals: 5))
        }
        self.flowers = flowers
        petals = (0..<12).map { _ in
            Petal(x: r.next(4, 60), y: r.next(5, 50), vx: jitter(26), vy: r.next(-30, -8), size: r.next(1.6, 3.2), turn: r.next(0, 2 * .pi), spin: jitter(5), color: r.pick([0, 1, 2, 3]))
        }

        let mid = (L + R) / 2, sx = r.next(min(mid, L + 16), max(mid, R - 16))
        squirrel = SquirrelSpot(x: sx, y: (-6...6).map { edge(sx + Double($0)) }.min() ?? edge(sx), facesRight: r.chance(0.5))
    }
}
