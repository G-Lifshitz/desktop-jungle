import CoreGraphics
import Foundation

func clamp(_ v: Double, _ lo: Double = 0, _ hi: Double = 1) -> Double { min(hi, max(lo, v)) }
func easeOut(_ t: Double) -> Double { 1 - pow(1 - clamp(t), 3) }
/// Eases out with a little overshoot, for things that pop.
func popOut(_ t: Double) -> Double {
    let u = clamp(t) - 1
    return 1 + 2.4 * u * u * u + 1.4 * u * u
}

/// Small seeded generator, so a file always gets the same plants.
struct SeededRandom {
    private var state: UInt32
    init(_ seed: UInt32) { state = seed }

    mutating func next(_ lo: Double = 0, _ hi: Double = 1) -> Double {
        state = state &+ 0x6D2B_79F5
        var t = (state ^ (state >> 15)) &* (1 | state)
        t = (t &+ ((t ^ (t >> 7)) &* (61 | t))) ^ t
        return lo + Double(t ^ (t >> 14)) / 4_294_967_296 * (hi - lo)
    }
    mutating func chance(_ p: Double) -> Bool { next() < p }
    mutating func pick<T>(_ list: [T]) -> T { list[Int(next(0, Double(list.count)))] }
}

extension CGColor {
    static func rgb(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> CGColor {
        CGColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: a)
    }
    static func hex(_ v: UInt32, _ a: Double = 1) -> CGColor {
        rgb(Double(v >> 16 & 255), Double(v >> 8 & 255), Double(v & 255), a)
    }
    /// Hue in degrees, saturation and lightness in percent.
    static func hsl(_ h: Double, _ s: Double, _ l: Double, _ a: Double = 1) -> CGColor {
        let s = s / 100, l = l / 100, c = s * min(l, 1 - l)
        func f(_ n: Double) -> Double {
            let k = (n + h / 30 + 24).truncatingRemainder(dividingBy: 12)
            return 255 * (l - c * max(-1, min(k - 3, 9 - k, 1)))
        }
        return rgb(f(0), f(8), f(4), a)
    }
}

typealias Shades = (light: CGColor, main: CGColor, dark: CGColor)

/// Thin drawing layer over a bitmap context with a top-left origin, measured in
/// "art points": an icon is always 64 across, whatever size Finder shows it.
struct Brush {
    let ctx: CGContext
    /// Pixels per art point.
    let scale: Double

    /// `size` in art points; `origin` is where (0,0) of the drawing sits.
    init?(size: Double, origin: Double = 0, scale: Double) {
        self.init(width: size, height: size, origin: origin, scale: scale)
    }
    init?(width: Double, height: Double, origin: Double = 0, scale: Double) {
        let w = Int((width * scale).rounded(.up)), h = Int((height * scale).rounded(.up))
        guard w > 0, h > 0, let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: scale, y: -scale)
        ctx.translateBy(x: origin, y: origin)
        self.ctx = ctx
        self.scale = scale
    }

    var image: CGImage? { ctx.makeImage() }

    func isolated(_ body: () throws -> Void) rethrows { ctx.saveGState(); defer { ctx.restoreGState() }; try body() }

    /// Context shadows ignore the transform, so offsets are in upward pixels.
    func shadow(_ on: Bool, blur: Double = 0, drop: Double = 0, alpha: Double = 0) {
        ctx.setShadow(offset: CGSize(width: 0, height: -drop * scale), blur: blur * scale,
                      color: on ? .rgb(8, 20, 8, alpha) : nil)
    }

    func fill(_ path: CGPath, _ color: CGColor) {
        ctx.setFillColor(color); ctx.addPath(path); ctx.fillPath()
    }
    func fill(_ path: CGPath, _ stops: [(Double, CGColor)], from: CGPoint, to: CGPoint) {
        guard let g = CGGradient(colorsSpace: ctx.colorSpace, colors: stops.map(\.1) as CFArray,
                                 locations: stops.map { CGFloat($0.0) }) else { return }
        isolated {
            ctx.addPath(path); ctx.clip()
            ctx.drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
    }
    /// A solid thing in the given style: shaded, cut from paper, or flat for pixels.
    func solid(_ path: CGPath, _ c: Shades, _ style: ArtStyle) {
        shadow(style != .pixel, blur: 1.8, drop: 1, alpha: 0.38)
        fill(path, c.main)
        shadow(false)
        guard style != .pixel else { return }
        let r = path.boundingBox
        if style == .botanical {
            fill(path, [(0, c.light), (0.5, c.main), (1, c.dark)], from: pt(r.minX + r.width * 0.2, r.minY), to: pt(r.minX + r.width * 0.55, r.maxY))
        } else {
            isolated { ctx.addPath(path); ctx.clip(); fill(CGPath(rect: CGRect(x: r.minX, y: r.minY, width: r.width * 0.42, height: r.height), transform: nil), .rgb(255, 255, 255, 0.16)) }
        }
    }
    func circle(_ x: Double, _ y: Double, _ r: Double, _ color: CGColor) { oval(x, y, r, r, color) }
    func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ color: CGColor) {
        ctx.setFillColor(color); ctx.fillEllipse(in: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
    }
    func stroke(_ path: CGPath, _ color: CGColor, _ width: Double) {
        ctx.setStrokeColor(color); ctx.setLineWidth(width); ctx.setLineCap(.round); ctx.setLineJoin(.round)
        ctx.addPath(path); ctx.strokePath()
    }
    /// Draws an image the right way up despite the flipped context.
    func draw(_ image: CGImage, x: Double, y: Double, size: Double) { draw(image, x: x, y: y, width: size, height: size) }
    func draw(_ image: CGImage, x: Double, y: Double, width: Double, height: Double) {
        isolated {
            ctx.translateBy(x: x, y: y + height); ctx.scaleBy(x: 1, y: -1)
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
    }
}

func shape(_ build: (CGMutablePath) -> Void) -> CGPath { let p = CGMutablePath(); build(p); return p }
func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
func middle(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
/// How high a hop is at `q`, if it lasts from `a` to `b`.
func hop(_ q: Double, from a: Double, to b: Double, high: Double) -> Double {
    let t = (q - a) / (b - a)
    return high * 4 * t * (1 - t)
}

extension CGMutablePath {
    /// Starts the path or goes on with it.
    func begin(_ first: Bool, _ p: CGPoint) { if first { move(to: p) } else { addLine(to: p) } }
}
