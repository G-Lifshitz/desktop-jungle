import AppKit

/// What the time of day and the state of the Mac do to the scenery.
extension Backdrop {
    private var hasSky: Bool { scene != .ocean }
    private var hasVolcano: Bool { scene == .jungle && effects.contains(.volcano) }
    var isNight: Bool { world.light == .night }

    /// A finished picture in the current light.
    func lit(_ image: CGImage?) -> CGImage? { WorldPainter.tint(image, WorldPainter.tints(world, scene)) }

    /// Thirsty things hang their heads, and a hot snowman slumps.
    func posture(_ seed: Int) -> CATransform3D {
        guard world.thirsty || (world.hot && scene == .snow) else { return CATransform3DIdentity }
        let lean = world.thirsty ? (seed % 2 == 0 ? 0.1 : -0.1) : 0
        return CATransform3DRotate(CATransform3DMakeScale(1.08, world.thirsty ? 0.8 : 0.72, 1), lean, 0, 0, 1)
    }

    /// Everything that stays put. Called once.
    func dressForWorld() {
        let wanted: Effect = world.light == .night ? .darkness : world.light == .day ? .hills : .sunset
        if effects.contains(wanted), let colors = WorldPainter.sky(world, scene) {
            let g = CAGradientLayer()
            g.colors = colors; g.startPoint = pt(0.5, 0); g.endPoint = pt(0.5, 1)
            g.frame = CGRect(x: 0, y: 0, width: size.width, height: size.height * (isNight ? 1 : 0.6))
            back.insertSublayer(g, at: 0)
        }
        if isNight, hasSky, effects.contains(.moon) {
            stars.fillColor = .rgb(255, 255, 255, 0.85)
            back.insertSublayer(stars, at: 1)
            moon.contents = WorldPainter.moon(phase: World.moonPhase(Date()), south: Scenery.isSouthern, style: style, scale: pixelsPerPoint)
            back.insertSublayer(moon, above: stars)
        }
        if hasVolcano { back.insertSublayer(volcano, below: ground); volcano.contents = volcanoPicture() }
        if isNight {
            if effects.contains(.glow), [.jungle, .forest, .spring, .autumn].contains(scene) {
                let glow = WorldPainter.glowingMushrooms(style: style, scale: pixelsPerPoint)
                for x in [0.17, 0.31, 0.47, 0.63, 0.83] { addExtra(glow, x: x, down: 7 + 14 * (x * 7).truncatingRemainder(dividingBy: 1), CGSize(width: 64, height: 48)) }
            }
            if effects.contains(.sleeper) { addSleeper(0.52) }
        }
        if world.crowded {
            var r = SeededRandom(4242)
            for i in 0..<22 {
                let picture = lit(SproutPainter.sprout(scene, seed: UInt32(1000 + i * 977), style: style, scale: pixelsPerPoint))
                addExtra(picture, x: (Double(i) + r.next(0.2, 0.8)) / 22, down: r.next(-2, 12), SproutPainter.size)
            }
        }
        if world.webs > 0 {
            let n = [0, 90.0, 140, 200][world.webs], picture = WorldPainter.web(size: n, style: style, scale: pixelsPerPoint)
            for right in world.webs > 1 ? [false, true] : [false] {
                let l = CALayer()
                l.contents = picture; l.bounds = CGRect(x: 0, y: 0, width: n, height: n)
                l.position = pt(right ? size.width - n / 2 : n / 2, size.height - 26 - n / 2)
                if right { l.transform = CATransform3DMakeScale(-1, 1, 1) }
                front.addSublayer(l); webs.append(l)
            }
        }
    }

    private func addSleeper(_ x: Double) {
        addExtra(lit(WorldPainter.animal(scene, asleep: true, style: style, scale: pixelsPerPoint)), x: x, down: 9, PerchPainter.runnerSize)
        sleeper = extras.last?.layer
    }

    /// Whoever was woken has had enough.
    func fallAsleep(at x: Double) {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        addSleeper(x / size.width); placeWorld(); moving.map(snore)
        CATransaction.commit()
    }

    private func volcanoPicture() -> CGImage? {
        let b = PixelArt.draw(width: 170, height: 104, origin: 0, style: style, scale: pixelsPerPoint) { WorldPainter.volcano($0, awake: self.world.hot, self.style) }
        // Fire shines in the dark.
        return world.hot ? b : lit(b)
    }

    private func addExtra(_ picture: CGImage?, x: Double, down: Double, _ size: CGSize) {
        let l = CALayer()
        l.contents = picture; l.anchorPoint = CGPoint(x: 0.5, y: 0); l.bounds = CGRect(origin: .zero, size: size); l.zPosition = down
        planted.addSublayer(l); extras.append((x, down, l))
    }

    /// Puts it all where the ground is now, clear of icons and their names.
    func placeWorld() {
        func covered(_ r: CGRect) -> Bool { iconFrames.contains { $0.insetBy(dx: -6, dy: -36).intersects(r) } }
        for (x, down, l) in extras {
            let at = pt(size.width * x, max(0, surface(size.width * x) - down) - 3)
            l.position = at
            l.isHidden = covered(CGRect(x: at.x - l.bounds.width / 2 + 10, y: at.y, width: l.bounds.width - 20, height: l.bounds.height - 6))
        }
        for w in webs { w.isHidden = covered(w.frame) }
        if hasVolcano {
            let x = size.width * 0.4
            volcano.frame = CGRect(x: x - 85, y: surface(x, highest: true) - 12, width: 170, height: 104)
            volcano.isHidden = covered(volcano.frame)
        }
        guard isNight, hasSky else { return }
        placeOwl()
        guard effects.contains(.moon) else { return }
        let spots = [0.12, 0.3, 0.5, 0.7].map { CGRect(x: size.width * $0, y: size.height * 0.8 - 36, width: 72, height: 72) }
        moon.frame = spots.first { !covered($0) } ?? spots[0]
        moon.isHidden = covered(moon.frame)
        var r = SeededRandom(99)
        stars.path = shape { p in
            for _ in 0..<90 {
                let c = pt(r.next(0, size.width), size.height * (1 - 0.62 * pow(r.next(), 1.4))), s = r.next(0.5, 1.5)
                if !covered(CGRect(x: c.x, y: c.y, width: 1, height: 1)), hypot(c.x - moon.frame.midX, c.y - moon.frame.midY) > 30 {
                    style == .pixel ? p.addRect(CGRect(x: c.x, y: c.y, width: 2, height: 2)) : p.addEllipse(in: CGRect(x: c.x - s, y: c.y - s, width: s * 2, height: s * 2))
                }
            }
        }
    }

    /// On top of the first thing it can sit on, whatever that is.
    private func placeOwl() {
        owl.removeFromSuperlayer()
        guard effects.contains(.owl), let l = props.first(where: { !$0.1.isHidden })?.1, let c = l.contents, let top = (c as! CGImage).highestPoint else { return }
        owl.contents = WorldPainter.owl(asleep: false, style: style, scale: pixelsPerPoint)   // bright, or nobody would see it
        owl.bounds = CGRect(x: 0, y: 0, width: 48, height: 46)
        owl.position = pt(l.bounds.width * top.x, l.bounds.height * (1 - top.y) + 23 - 6)
        l.addSublayer(owl)   // so it sways along
    }

    // MARK: Moving

    /// Adds the time of day's own creatures. Only a few small layers at a time.
    func addCreatures(to all: CALayer) {
        if world.hot {
            guard hasVolcano, !volcano.isHidden else { return }
            let puff = WorldPainter.puff(style: style, scale: pixelsPerPoint)
            for i in 0..<4 {
                let l = CALayer(), x = volcano.frame.midX, y = volcano.frame.maxY - 24
                l.contents = puff; l.bounds = CGRect(x: 0, y: 0, width: 32, height: 32); l.opacity = 0
                loop(l, seconds: 9, at: Double(i) / 4, path: (0...12).map { let q = Double($0) / 12; return pt(x + 70 * q * q + sin(q * 7) * 6, y + 150 * q) }, opacity: [0, 0.8, 0.5, 0], grow: 2.2)
                all.addSublayer(l)
            }
            return
        }
        let warm: [Scene] = [.jungle, .spring, .summer, .forest]
        if world.light == .day || world.light == .dawn, effects.contains(.butterflies), warm.contains(scene) {
            for i in 0..<3 {
                let l = CALayer(), y = surface(size.width / 2) + 70 + Double(i) * 46, from = -60.0, to = size.width + 60, right = i != 1
                l.contents = lit(WorldPainter.butterfly(i, style: style, scale: pixelsPerPoint)); l.bounds = CGRect(x: 0, y: 0, width: 22, height: 22)
                loop(l, seconds: [70, 95, 82][i], at: [0.3, 0.55, 0.75][i], path: (0...80).map { k in
                    let q = Double(k) / 80; return pt(from + (to - from) * (right ? q : 1 - q), y + sin(q * 34 + Double(i)) * 24 + sin(q * 13) * 30)
                })
                let flap = CABasicAnimation(keyPath: "transform.scale.x")
                flap.fromValue = 1; flap.toValue = 0.25; flap.duration = 0.16; flap.autoreverses = true; flap.repeatCount = .infinity
                l.add(flap, forKey: "flap")
                all.addSublayer(l)
            }
        }
        guard isNight else { return }
        if scene == .ocean {
            let picture = !effects.contains(.glow) ? nil : WorldPainter.jellyfish(style: style, scale: pixelsPerPoint)
            for (i, x) in [0.28, 0.6].enumerated() where picture != nil {
                let l = CALayer(); l.contents = picture; l.bounds = CGRect(x: 0, y: 0, width: 60, height: 84)
                loop(l, seconds: [58, 74][i], at: [0.4, 0.7][i], path: (0...60).map { k in
                    let q = Double(k) / 60; return pt(size.width * x + sin(q * 9) * 50, -90 + (size.height + 180) * q + sin(q * 70) * 7)
                })
                all.addSublayer(l)
            }
        } else if owl.superlayer != nil {
            let shut = CALayer()
            shut.contents = WorldPainter.owl(asleep: true, style: style, scale: pixelsPerPoint); shut.frame = owl.bounds; shut.opacity = 0
            blink(shut); owl.sublayers?.forEach { $0.removeFromSuperlayer() }; owl.addSublayer(shut)
        }
        snore(in: all)
    }

    private func snore(in all: CALayer) {
        guard let sleeper, !sleeper.isHidden else { return }
        let z = WorldPainter.zed(style: style, scale: pixelsPerPoint)
        for i in 0..<3 {
            let l = CALayer(), x = sleeper.frame.midX - 12, y = sleeper.frame.minY + 32
            l.contents = z; l.bounds = CGRect(x: 0, y: 0, width: 14, height: 14); l.opacity = 0
            loop(l, seconds: 4.5, at: Double(i) / 3, path: (0...10).map { let q = Double($0) / 10; return pt(x - 16 * q + sin(q * 8) * 4, y + 46 * q) }, opacity: [0, 1, 0.8, 0])
            all.addSublayer(l); snores.append(l)
        }
    }

    private func blink(_ l: CALayer) {
        let a = CAKeyframeAnimation(keyPath: "opacity")
        a.values = [0, 1, 0, 1, 0]; a.keyTimes = [0, 0.6, 0.63, 0.9, 0.925, 1]; a.calculationMode = .discrete; a.duration = 7; a.repeatCount = .infinity
        l.add(a, forKey: "blink")
    }

    private func loop(_ l: CALayer, seconds: Double, at start: Double, path: [CGPoint], opacity: [Double]? = nil, grow: Double? = nil) {
        l.position = pt(-200, -200)
        let move = CAKeyframeAnimation(keyPath: "position"); move.values = path
        var list: [CAAnimation] = [move]
        if let opacity { let f = CAKeyframeAnimation(keyPath: "opacity"); f.values = opacity; list.append(f) }
        if let grow { let g = CABasicAnimation(keyPath: "transform.scale"); g.fromValue = 0.6; g.toValue = grow; list.append(g) }
        let g = CAAnimationGroup(); g.animations = list; g.duration = seconds; g.repeatCount = .infinity; g.timeOffset = seconds * start
        l.add(g, forKey: "loop")
    }

    // MARK: Moments

    /// Clicked while asleep: up with a start, for a while or off behind the hill.
    func wake() {
        guard let l = sleeper else { return }
        sleeper = nil
        snores.forEach { $0.removeFromSuperlayer() }; snores = []
        extras.removeAll { $0.layer === l }
        if let residents, residents.isMoving { l.removeFromSuperlayer(); return residents.woke(at: l.position.x) }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        l.contents = lit(PerchPainter.runner(scene, .stop, style: style, scale: pixelsPerPoint))
        CATransaction.commit()
        guard !calm else { return l.removeFromSuperlayer() }
        let p = l.position, a = CAKeyframeAnimation(keyPath: "position")
        a.values = (0...20).map { k in let q = Double(k) / 20; return pt(p.x - 34 * q, p.y + 46 * 4 * q * (1 - q) - 60 * q * q) }
        a.duration = 0.9; a.fillMode = .forwards; a.isRemovedOnCompletion = false
        let fade = CAKeyframeAnimation(keyPath: "opacity"); fade.values = [1, 1, 0]; fade.duration = 0.9; fade.fillMode = .forwards; fade.isRemovedOnCompletion = false
        l.add(fade, forKey: "fade")
        flying(l, a, 0.9)
        toss(from: p, count: 8, power: 0.8)
    }

    /// The charger is in: everything stretches, and stands up if it was drooping.
    func perk(from was: World) {
        guard !calm else { return }
        let drooped = was.thirsty && !world.thirsty
        for (i, l) in (props.map(\.1) + sprouts.map(\.1)).enumerated() where !l.isHidden {
            let up = CASpringAnimation(keyPath: "transform.scale.y")
            up.fromValue = drooped ? 0.8 : 0.93; up.toValue = 1; up.damping = 6; up.stiffness = 120; up.duration = min(2.5, up.settlingDuration)
            up.beginTime = CACurrentMediaTime() + Double(i) * 0.05; up.fillMode = .backwards
            l.add(up, forKey: "perk")
            toss(from: pt(l.frame.midX, l.frame.minY + 10), count: 5, power: 1)
        }
    }

    /// You're back early, and they weren't expecting you.
    func party() {
        guard !calm, !partying else { return }
        let picture = lit(WorldPainter.animal(scene, hat: true, style: style, scale: pixelsPerPoint)), w = PerchPainter.runnerSize.width, h = PerchPainter.runnerSize.height + 22
        let confetti = [0xF0759C, 0xFFC933, 0x7FB8FF, 0x8CC84B, 0xA58BE0].compactMap { c -> CGImage? in
            guard let b = Brush(size: 8, scale: 2) else { return nil }
            b.fill(CGPath(rect: CGRect(x: 1, y: 2, width: 6, height: 4), transform: nil), .hex(UInt32(c))); return b.image
        }
        let long = 6.0
        partying = true
        DispatchQueue.main.asyncAfter(deadline: .now() + long) { [weak self] in self?.partying = false }
        for (i, x) in [0.28, 0.36, 0.44, 0.52, 0.6].enumerated() {
            let l = CALayer(), at = pt(size.width * x, surface(size.width * x) - 8)
            guard !iconFrames.contains(where: { $0.insetBy(dx: -30, dy: -50).contains(pt(at.x, at.y + 20)) }) else { continue }
            l.contents = picture; l.bounds = CGRect(x: 0, y: 0, width: w, height: h); l.anchorPoint = CGPoint(x: 0.5, y: 0); l.position = at; l.zPosition = 60; l.opacity = 0
            if i % 2 == 1 { l.transform = CATransform3DMakeScale(-1, 1, 1) }
            let hop = CAKeyframeAnimation(keyPath: "position.y")
            hop.values = (0...150).map { k in let t = Double(k) / 150 * 11 + Double(i) * 0.4; return at.y + 26 * abs(sin(t * .pi / 2 * 1.6)) }
            // Then they notice you.
            let fade = CAKeyframeAnimation(keyPath: "opacity"); fade.values = [0, 1, 1, 0]; fade.keyTimes = [0, 0.03, 0.94, 1]
            let g = CAAnimationGroup(); g.animations = [hop, fade]; g.duration = long
            planted.addSublayer(l); flying(l, g, long)
            for _ in 0..<12 {
                let dx = Double.random(in: -90...90), up = Double.random(in: 90...210), late = Double.random(in: 0...3)
                DispatchQueue.main.asyncAfter(deadline: .now() + late) { [weak self] in
                    self?.fly(confetti.randomElement()!, 8, seconds: 2.2, (0...16).map { let q = Double($0) / 16; return pt(at.x + dx * q, at.y + 40 + up * 4 * q * (1 - q) * 0.7 - 40 * q) })
                }
            }
        }
    }
}

extension CGImage {
    /// The topmost solid spot, as parts of the width and height from the top left.
    var highestPoint: CGPoint? {
        let w = 64, h = 64
        guard let b = Brush(width: Double(w), height: Double(h), scale: 1) else { return nil }
        b.draw(self, x: 0, y: 0, width: Double(w), height: Double(h))
        guard let px = b.ctx.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
        for y in 0..<h {
            let hits = (0..<w).filter { px[(y * b.ctx.bytesPerRow) + $0 * 4 + 3] > 110 }
            if let l = hits.first, let r = hits.last { return CGPoint(x: (Double(l + r) / 2 + 0.5) / Double(w), y: Double(y) / Double(h)) }
        }
        return nil
    }
}
