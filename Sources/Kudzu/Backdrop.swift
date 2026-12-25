import AppKit

/// An icon to stay clear of, and to land on if its outline is known. Frame is global, top-left origin.
struct BackdropIcon: Equatable {
    let id: String
    let frame: CGRect
    let shape: IconShape?
    static func == (a: BackdropIcon, b: BackdropIcon) -> Bool { a.id == b.id && a.frame == b.frame && a.shape === b.shape }
}

/// The scenery on one display: the ground, what stands on it and what moves about.
/// Still things are finished pictures. Moving things are animated by macOS, and
/// only while someone can see them.
final class Backdrop {
    let back = CALayer()    // behind the plants
    let front = CALayer()   // over the plants, under a bloom
    let scene: Scene, style: ArtStyle
    let size: CGSize, pixelsPerPoint: Double, garden: Garden
    private let floor: Double
    let ground = CALayer(), planted = CALayer()
    private let toppings = CALayer()
    private(set) var props: [(Prop, CALayer)] = []
    private var toppingLayers: [String: CALayer] = [:]
    private var icons: [String: BackdropIcon] = [:]
    private var depth: Double?, placed = false
    private(set) var moving: CALayer?
    var isMoving: Bool { moving != nil }

    // For playing with the ground, see BackdropTouch.swift.
    var sprouts: [(Garden.Sprout, CALayer)] = []
    private(set) var iconFrames: [CGRect] = []
    private(set) var rollerLayer: CALayer?
    var visitor: CALayer?
    var brushed = 0.0, partying = false

    // The time of day and the state of the Mac, see BackdropWorld.swift.
    let world: World, effects: Effects
    let stars = CAShapeLayer(), moon = CALayer(), owl = CALayer(), volcano = CALayer()
    var extras: [(x: Double, down: Double, layer: CALayer)] = [], webs: [CALayer] = [], snores: [CALayer] = []
    var sleeper: CALayer?
    private(set) var residents: Residents?
    /// See BackdropFinds.swift. `onFind` says whether it's a new one.
    var visit: Visit?, onFind: (Find) -> Bool = { _ in false }
    lazy var crumbs = BackdropPainter.crumbs(scene, style)

    /// `floor` is how high the Dock reaches, from the bottom of the screen.
    init(_ scene: Scene, _ style: ArtStyle, size: CGSize, floor: Double, pixelsPerPoint: Double, garden: Garden = Garden(), world: World = World(), effects: Effects = .all) {
        self.scene = scene; self.style = style; self.size = size; self.floor = floor; self.pixelsPerPoint = pixelsPerPoint; self.garden = garden; self.world = world.only(effects); self.effects = effects
        for l in [back, front, planted] { l.frame = CGRect(origin: .zero, size: size); l.masksToBounds = true }
        back.zPosition = -1; front.zPosition = 0.5
        for p in effects.contains(.props) ? BackdropPainter.props(scene) : [] {
            let l = CALayer()
            l.contents = lit(PixelArt.draw(width: p.width, height: p.height, origin: 0, style: style, scale: pixelsPerPoint) { p.draw($0, style) })
            l.transform = posture(props.count)
            l.anchorPoint = CGPoint(x: 0.5, y: 0)   // sways from the root
            back.addSublayer(l); props.append((p, l))
        }
        back.addSublayer(ground); back.addSublayer(planted); front.addSublayer(toppings)
        dressForWorld()
        if effects.contains(.residents) { residents = Residents(self) }
    }

    /// `place` turns a global frame into one on this display.
    func show(_ new: [BackdropIcon], place: (CGRect) -> CGRect) {
        let before = icons, was = standing
        icons = Dictionary(new.map { ($0.id, $0) }) { $1 }
        let frames = icons.mapValues { place($0.frame) }.filter { $0.value.intersects(back.bounds) }
        for (id, l) in toppingLayers where frames[id] == nil { l.removeFromSuperlayer(); toppingLayers[id] = nil }
        if effects.contains(.toppings), BackdropPainter.hasTopping(scene) {
            for (id, frame) in frames {
                guard let icon = icons[id], let shape = icon.shape else { continue }
                let zoom = frame.width / 64, pad = SnowPainter.padding * zoom, known = toppingLayers[id], layer = known ?? CALayer()
                layer.frame = frame.insetBy(dx: -pad, dy: -pad)
                if known == nil || before[id]?.shape !== icon.shape || before[id]?.frame.width != icon.frame.width {
                    layer.contents = BackdropPainter.topping(scene, shape, seed: stableHash(id), style: style, scale: zoom * pixelsPerPoint)
                }
                if known == nil { toppings.addSublayer(layer); toppingLayers[id] = layer }
            }
        }
        // Don't bury the names under the lowest icons; they take about 40 points.
        let room = clamp(frames.values.map { Double($0.minY) - 40 - floor }.min() ?? .infinity, 6, 44)
        if room != depth {
            depth = room
            let height = floor + room + BackdropPainter.headroom
            ground.frame = CGRect(x: 0, y: 0, width: size.width, height: height)
            if effects.contains(.hills) { ground.contents = lit(BackdropPainter.ground(scene, width: size.width, height: height, depth: room, style: style, scale: pixelsPerPoint)) }
        }
        let now = Array(frames.values).sorted { ($0.minX, $0.minY) < ($1.minX, $1.minY) }
        guard now != iconFrames || !placed else { return }
        iconFrames = now; placed = true
        placeProps(avoiding: iconFrames)
        showSprouts()
        placeWorld()
        residents?.place()
        placeVisit()
        // Smoke, snores and whatever rolls by belong to things that aren't there any more.
        if isMoving, was != standing { setMoving(false); setMoving(true) }
    }

    /// Where the things are that something moving starts from.
    private var standing: [CGRect] {
        [CGRect(x: 0, y: surface(0), width: 0, height: 0)] + [sleeper, volcano, owl.superlayer].map { $0.map { $0.isHidden ? .zero : $0.frame } ?? .zero }
    }

    /// How high the front hill, or the highest one, is at `x` from the bottom of the screen.
    func surface(_ x: Double, highest: Bool = false) -> Double {
        let depth = depth ?? 0
        return floor + depth + BackdropPainter.headroom
            - (highest ? BackdropPainter.horizon(x, depth: depth) : BackdropPainter.surface(x, depth: depth))
    }

    /// Stretches of ground with no icon or name in the way, for whoever walks there.
    func spans() -> [ClosedRange<Double>] {
        let taken = iconFrames.map { $0.insetBy(dx: -8, dy: -38) }, end = size.width - 34
        var list: [ClosedRange<Double>] = [], from: Double?
        for x in Swift.stride(from: 34.0, through: end, by: 8) {
            let free = !taken.contains { $0.intersects(CGRect(x: x - 28, y: surface(x) - 16, width: 56, height: 66)) }
            if free, from == nil { from = x }
            if let start = from, !free || x + 8 > end { if x - start >= 24 { list.append(start...(free ? x : x - 8)) }; from = nil }
        }
        return list
    }

    /// Everything stands wherever there's no icon, or stays away.
    private func placeProps(avoiding frames: [CGRect]) {
        var taken = frames.map { $0.insetBy(dx: -30, dy: -44) }
        for (p, layer) in props {
            let spot = p.spots.map { q -> CGRect in
                let x = size.width * q
                return CGRect(x: x - p.width / 2, y: surface(x, highest: true) - 9, width: p.width, height: p.height)
            }.first { spot in !taken.contains { $0.intersects(spot) } }
            layer.isHidden = spot == nil
            if let spot { layer.bounds = CGRect(origin: .zero, size: spot.size); layer.position = pt(spot.midX, spot.minY); taken.append(spot) }
        }
    }

    // MARK: Moving

    func setMoving(_ on: Bool) {
        residents?.setMoving(on && !world.hot)
        liven(on)
        guard on != (moving != nil) else { return }
        guard on else { moving?.removeFromSuperlayer(); moving = nil; rollerLayer = nil; snores = []; owl.sublayers?.forEach { $0.removeFromSuperlayer() }; return }
        let all = CALayer()
        all.frame = front.bounds
        // A Mac that's hot or working hard gets a mostly still picture.
        if !world.hot, effects.contains(.drift) { drift(in: all) }
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0; fade.duration = 1.2
        all.add(fade, forKey: "fade")
        addCreatures(to: all)
        if !world.hot { switch scene {
        case .jungle, .forest, .spring, .summer, .autumn: if effects.contains(.fireflies), world.light == .dusk || isNight { all.addSublayer(fireflies()) }
        case .ocean where effects.contains(.fish):
            for (i, kind) in OceanPainter.Fish.allCases.enumerated() { all.addSublayer(fish(kind, i)) }
        default: break
        } }
        if !world.hot, effects.contains(.roller), scene == .desert || scene == .summer { all.addSublayer(roller()) }
        front.insertSublayer(all, at: 0)
        moving = all
    }

    /// Every bit loops from one edge to the other, each at its own point on the way,
    /// so the air is full from the first moment.
    private func drift(in all: CALayer) {
        var r = SeededRandom(UInt32.random(in: 1...9999))
        let up = scene == .ocean, sway = scene == .autumn ? 60.0 : 24.0
        for d in BackdropPainter.drifts(scene, style) {
            for _ in 0..<max(1, Int(d.rate * size.width / 1500 * size.height / d.speed)) {
                let l = CALayer(), side = d.size * r.next(0.7, 1.3), x = r.next(0, size.width), lean = r.next(-60, 60), wave = r.next(0, 6)
                l.contents = d.picture
                if style == .pixel { l.magnificationFilter = .nearest }
                l.bounds = CGRect(x: 0, y: 0, width: side, height: side)
                l.opacity = Float(d.alpha)
                l.position = CGPoint(x: -100, y: -100)
                let low = up ? floor : -20, high = size.height + 20
                forever(l, shape { p in
                    for k in 0...16 {
                        let q = Double(k) / 16
                        p.begin(k == 0, pt(x + lean * q + sin(q * 12 + wave) * sway / 2, up ? low + (high - low) * q : high - (high - low) * q))
                    }
                }, seconds: (high - low) / (d.speed * r.next(0.8, 1.25)), startingAt: r.next())
                if style != .pixel, !up {
                    let spin = CABasicAnimation(keyPath: "transform.rotation.z")
                    spin.byValue = r.pick([-2, 2]) * Double.pi; spin.duration = r.next(5, 12); spin.repeatCount = .infinity
                    l.add(spin, forKey: "spin")
                }
                all.addSublayer(l)
            }
        }
    }

    private func fireflies() -> CALayer {
        let e = CAEmitterLayer(), c = CAEmitterCell()
        e.frame = front.bounds
        e.emitterShape = .rectangle
        e.emitterPosition = CGPoint(x: size.width / 2, y: floor + size.height * 0.2)
        e.emitterSize = CGSize(width: size.width, height: size.height * 0.4)
        c.contents = BackdropPainter.firefly(style)
        c.scale = 0.5; c.scaleRange = 0.2
        c.velocity = 12; c.velocityRange = 8; c.emissionRange = 2 * .pi
        // Each one fades in, then slowly out.
        c.color = .rgb(255, 255, 255, 0.9); c.alphaSpeed = -0.16
        c.lifetime = 6; c.birthRate = Float(1.6 * size.width / 1500)
        e.emitterCells = [c]
        return e
    }

    private func forever(_ layer: CALayer, _ path: CGPath, seconds: Double, startingAt q: Double) {
        let a = CAKeyframeAnimation(keyPath: "position")
        a.path = path; a.calculationMode = .paced; a.duration = seconds; a.repeatCount = .infinity
        a.timeOffset = seconds * q
        layer.add(a, forKey: "path")
    }

    private func fish(_ kind: OceanPainter.Fish, _ i: Int) -> CALayer {
        let l = CALayer(), zoom = [1.15, 1.5, 0.9][i], right = i == 1, y = size.height * [0.3, 0.55, 0.78][i]
        l.contents = lit(BackdropPainter.fish(kind, style, scale: zoom * pixelsPerPoint))
        l.bounds = CGRect(x: 0, y: 0, width: 40 * zoom, height: 32 * zoom)
        if right { l.transform = CATransform3DMakeScale(-1, 1, 1) }
        l.position = CGPoint(x: -200, y: 0)
        // Starts and ends well off the screen, so it's sometimes away.
        let path = shape { p in
            for k in 0...60 {
                let q = Double(k) / 60, x = -300 + (size.width + 600) * (right ? q : 1 - q)
                p.begin(k == 0, pt(x, y + sin(q * 11 + Double(i)) * 26))
            }
        }
        forever(l, path, seconds: [62, 48, 80][i], startingAt: [0.35, 0.6, 0.2][i])
        return l
    }

    private func roller() -> CALayer {
        let l = CALayer(), r = 21.0, wide: Double = 32 * r / 13
        l.contents = lit(BackdropPainter.roller(scene, style, scale: r / 13 * pixelsPerPoint))
        l.bounds = CGRect(x: 0, y: 0, width: wide, height: wide)
        l.position = CGPoint(x: -200, y: 0)
        let from = -300.0, length: Double = size.width + 1200, seconds = 34.0
        let path = shape { p in
            for k in 0...240 {
                let x: Double = from + length * (Double(k) / 240)
                p.begin(k == 0, pt(x, surface(clamp(x, 0, size.width)) + r - 5 + abs(sin(x * 0.012)) * 26))
            }
        }
        forever(l, path, seconds: seconds, startingAt: 0.25)
        let spin = CABasicAnimation(keyPath: "transform.rotation.z")
        spin.byValue = -2 * Double.pi; spin.duration = 2 * .pi * r / (length / seconds) * 1.3; spin.repeatCount = .infinity
        l.add(spin, forKey: "spin")
        rollerLayer = l
        return l
    }
}
