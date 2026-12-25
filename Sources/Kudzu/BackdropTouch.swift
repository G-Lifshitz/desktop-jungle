import AppKit

/// Playing with the ground: brushing past things, shaking them, planting and picking.
/// Points are in the display's own coordinates, from the bottom left.
extension Backdrop {
    enum Target: Equatable { case sprout(Int), prop(Int), resident(Int), find, sleeper, roller, ground }

    var calm: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    /// What a click would do something to. Everything else is left to Finder.
    func target(at p: CGPoint) -> Target? {
        guard let t = under(p) else { return nil }
        switch t {
        case .find: return t
        case .sprout, .ground: return effects.contains(.plant) ? t : nil
        case .prop, .resident, .sleeper, .roller: return effects.contains(.shake) ? t : nil
        }
    }

    func canBrush(at p: CGPoint) -> Bool { effects.contains(.brush) && !calm && under(p) != nil }

    /// What's under the pointer. Never an icon or its name.
    private func under(_ p: CGPoint) -> Target? {
        guard effects.contains(.hills), !iconFrames.contains(where: { covers($0, p) }) else { return nil }
        if let sleeper, !sleeper.isHidden, sleeper.touches(p) { return .sleeper }
        if let l = visit?.layer, l.frame.insetBy(dx: 10, dy: 2).contains(p) { return .find }
        if let i = residents?.one(at: p) { return .resident(i) }
        if let i = sprouts.lastIndex(where: { !$0.1.isHidden && $0.1.touches(p) }) { return .sprout(i) }
        if let l = rollerLayer?.presentation(), hypot(l.position.x - p.x, l.position.y - p.y) < 24 { return .roller }
        if p.y <= surface(p.x) + 2 { return .ground }
        return props.lastIndex { !$0.1.isHidden && $0.1.touches(p) }.map(Target.prop)
    }

    /// The icon with its name.
    private func covers(_ icon: CGRect, _ p: CGPoint) -> Bool {
        CGRect(x: icon.minX - 20, y: icon.minY - 40, width: icon.width + 40, height: icon.height + 44).contains(p)
    }

    /// Returns true if it changed what's planted. `again` is the second press of a
    /// double-click, which mustn't pick what the first one planted.
    @discardableResult
    func press(at p: CGPoint, visitors: Bool = true, again: Bool = false) -> Bool {
        switch target(at: p) {
        case .sprout(let i):
            var list = garden[scene]
            guard i < list.count else { return false }
            let l = sprouts[i].1
            if again { sway(l, 0.13); return false }
            toss(from: pt(l.frame.midX, l.frame.minY + 8), count: 14, power: 1)
            list.remove(at: i); garden[scene] = list
            showSprouts()
            return true
        case .ground:
            var list = garden[scene]
            guard list.count < Garden.most else { say("The ground is full. Click a plant to pick it.", at: pt(p.x, p.y + 60)); return false }
            toss(from: p, count: 9, power: 0.8)
            let new = Garden.Sprout(x: p.x / size.width, down: surface(p.x) - p.y, seed: .random(in: 1 ... .max))
            // Not where it would hide an icon or its name.
            guard !iconFrames.contains(where: { $0.insetBy(dx: -10, dy: -40).intersects(place(new)) }) else { return false }
            list.append(new); garden[scene] = list
            showSprouts()
            if !calm, let l = sprouts.last?.1 {
                let grow = CASpringAnimation(keyPath: "transform.scale")
                grow.fromValue = 0.02; grow.toValue = 1; grow.damping = 9; grow.stiffness = 140; grow.duration = grow.settlingDuration
                l.add(grow, forKey: "grow")
            }
            return true
        case .prop(let i):
            let l = props[i].1
            sway(l, 0.13)
            shower(from: l.frame)
            if effects.contains(.feed) { residents?.drop(from: pt(l.frame.midX, l.frame.midY + l.frame.height * 0.2)) }
            if visitors, .random(in: 0..<3) == 0 { popUp(beside: l.frame) }
        case .resident(let i): residents?.poke(i, from: p)
        case .find: takeFind()
        case .sleeper: wake()
        case .roller: kick()
        case nil: break
        }
        return false
    }

    /// The pointer moved across the ground.
    func brush(from a: CGPoint, to p: CGPoint) {
        guard effects.contains(.brush), !calm, let target = under(p) else { return }
        let dx = Double(p.x - a.x)
        for l in props.map(\.1) + sprouts.map(\.1) where !l.isHidden && l.animation(forKey: "sway") == nil && l.touches(p) {
            sway(l, clamp(-dx * 0.012, -0.12, 0.12))
        }
        brushed += hypot(dx, p.y - a.y)
        guard target == .ground, brushed > 22 else { return }
        brushed = 0
        toss(from: p, count: 2, power: clamp(abs(dx) / 40, 0.25, 0.8))
    }

    // MARK: Planted things

    private func place(_ s: Garden.Sprout) -> CGRect {
        let x = size.width * s.x, w = SproutPainter.size.width, h = SproutPainter.size.height
        return CGRect(x: x - w / 2, y: max(0, surface(x) - s.down) - 3, width: w, height: h)
    }

    /// Matches the layers to what's planted, and keeps them clear of icons.
    func showSprouts() {
        let list = effects.contains(.plant) ? garden[scene] : []
        CATransaction.begin(); CATransaction.setDisableActions(true)
        sprouts = sprouts.filter { s, l in
            if list.contains(s) { return true }
            l.removeFromSuperlayer(); return false
        }
        sprouts = list.map { s in
            let l = sprouts.first { $0.0 == s }?.1 ?? {
                let l = CALayer()
                l.anchorPoint = CGPoint(x: 0.5, y: 0)
                l.contents = lit(SproutPainter.sprout(scene, seed: s.seed, style: style, scale: pixelsPerPoint))
                l.transform = posture(Int(s.seed % 2))
                planted.addSublayer(l)
                return l
            }()
            let frame = place(s)
            l.bounds = CGRect(origin: .zero, size: frame.size); l.position = pt(frame.midX, frame.minY)
            l.zPosition = s.down   // lower down is nearer
            l.isHidden = iconFrames.contains { $0.insetBy(dx: -4, dy: -34).intersects(frame.insetBy(dx: 12, dy: 6)) }
            return (s, l)
        }
        CATransaction.commit()
    }

    // MARK: Motion

    private func sway(_ l: CALayer, _ angle: Double) {
        guard !calm, angle != 0 else { return }
        let a = CAKeyframeAnimation(keyPath: "transform.rotation.z"), rest = l.value(forKeyPath: "transform.rotation.z") as? Double ?? 0
        a.values = (0...40).map { let q = Double($0) / 40; return rest + angle * exp(-4.2 * q) * sin(q * 22) }
        a.duration = 1.3
        l.add(a, forKey: "sway")
    }

    /// Throws up a little of whatever the ground is made of.
    func toss(from p: CGPoint, count: Int, power: Double) {
        guard !calm else { return }
        let bits = crumbs
        guard !bits.isEmpty else { return }
        for _ in 0..<count {
            let (image, side) = bits.randomElement()!, dx = Double.random(in: -46...46) * power, up = Double.random(in: 16...62) * power
            fly(image, side * .random(in: 0.6...1.1), seconds: .random(in: 0.5...0.9), (0...8).map { let q = Double($0) / 8; return pt(p.x + dx * q, p.y + up * 4 * q * (1 - q) - 8 * q) })
        }
    }

    /// Things drop out of a shaken tree, bounce and fade. Bubbles go up instead.
    private func shower(from box: CGRect) {
        guard !calm, let image = SproutPainter.treat(scene, style: style, scale: pixelsPerPoint) else { return }
        for _ in 0..<Int.random(in: 3...5) {
            let x = Double.random(in: box.minX + box.width * 0.25...box.maxX - box.width * 0.25), top = Double.random(in: box.midY...box.maxY - 10), dx = Double.random(in: -30...30)
            let end = scene == .ocean ? top + 170 : surface(clamp(x + dx, 0, size.width)) + 5
            fly(image, 20, seconds: scene == .ocean ? 2.4 : 1.5, (0...30).map { k -> CGPoint in
                let q = Double(k) / 30
                if scene == .ocean { return pt(x + sin(q * 9) * 8, top + (end - top) * q) }
                // Down, one bounce, one smaller one.
                let y: Double = q < 0.4 ? 1 - pow(q / 0.4, 2) : 0
                let up: Double = q < 0.4 ? 0 : q < 0.72 ? hop(q, from: 0.4, to: 0.72, high: 20) : q < 0.9 ? hop(q, from: 0.72, to: 0.9, high: 6) : 0
                return pt(x + dx * min(1, q * 1.1), end + (top - end) * y + up)
            })
        }
        toss(from: pt(box.midX, box.midY + box.height * 0.2), count: 12, power: 1.1)
    }

    func fly(_ image: CGImage, _ side: Double, seconds: Double, _ path: [CGPoint]) {
        let l = CALayer()
        l.contents = image; l.bounds = CGRect(x: 0, y: 0, width: side, height: side); l.opacity = 0
        if style == .pixel { l.magnificationFilter = .nearest }
        let move = CAKeyframeAnimation(keyPath: "position"); move.values = path
        let fade = CAKeyframeAnimation(keyPath: "opacity"); fade.values = [1, 1, 0]; fade.keyTimes = [0, 0.7, 1]
        let spin = CABasicAnimation(keyPath: "transform.rotation.z"); spin.byValue = Double.random(in: -5...5)
        let g = CAAnimationGroup(); g.animations = [move, fade, spin]; g.duration = seconds
        flying(l, g, seconds)
        front.addSublayer(l)
    }

    /// Runs an animation and takes the layer away after it.
    func flying(_ l: CALayer, _ a: CAAnimation, _ seconds: Double) {
        l.add(a, forKey: "fly")
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { l.removeFromSuperlayer() }
    }

    /// Whoever lives here looks out from behind the hill.
    private func popUp(beside box: CGRect) {
        guard !calm, visitor == nil else { return }
        let w = PerchPainter.runnerSize.width, h = PerchPainter.runnerSize.height, left = box.midX > size.width / 2
        let x = clamp(left ? box.minX - 10 : box.maxX + 10, 40, size.width - 40), y = surface(x)
        let l = CALayer()
        l.contents = lit(PerchPainter.runner(scene, .stop, style: style, scale: pixelsPerPoint))
        l.bounds = CGRect(x: 0, y: 0, width: w, height: h); l.position = pt(x, y - h)
        if !left { l.transform = CATransform3DMakeScale(-1, 1, 1) }
        let move = CAKeyframeAnimation(keyPath: "position.y"), low = y - h / 2 - 4, high = y + h / 2 - 9
        move.values = [low, high + 5, high, high, low]; move.keyTimes = [0, 0.1, 0.15, 0.88, 1]; move.duration = 2.6
        back.insertSublayer(l, below: ground)
        visitor = l
        flying(l, move, move.duration)
        DispatchQueue.main.asyncAfter(deadline: .now() + move.duration) { [weak self] in self?.visitor = nil }
    }

    /// Sends the ball or tumbleweed bouncing.
    private func kick() {
        guard let l = rollerLayer, l.animation(forKey: "kick") == nil else { return }
        if let p = l.presentation()?.position { toss(from: p, count: 8, power: 0.9) }
        let a = CAKeyframeAnimation(keyPath: "position")
        a.isAdditive = true; a.duration = 2.2
        let hops: [(from: Double, long: Double, high: Double)] = [(0, 0.5, 190), (0.5, 0.28, 70), (0.78, 0.15, 22), (0.93, 0.07, 6)]
        a.values = (0...44).map { k in
            let q = Double(k) / 44, h = hops.last { q >= $0.from }!, t = min(1, (q - h.from) / h.long)
            return NSValue(point: pt(0, h.high * 4 * t * (1 - t)))
        }
        l.add(a, forKey: "kick")
    }
}

extension CALayer {
    /// Whether there's something drawn close to `p`, in the superlayer's coordinates.
    func touches(_ p: CGPoint) -> Bool {
        guard frame.contains(p), let contents, CFGetTypeID(contents as CFTypeRef) == CGImage.typeID else { return false }
        let image = contents as! CGImage, k = Double(image.width) / frame.width, reach = 5 * k
        let spot = CGRect(x: (p.x - frame.minX) * k - reach, y: (frame.maxY - p.y) * k - reach, width: reach * 2, height: reach * 2)
        guard let part = image.cropping(to: spot), let b = Brush(size: 1, scale: 1) else { return false }
        b.ctx.interpolationQuality = .medium
        b.ctx.draw(part, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return b.ctx.data.map { $0.assumingMemoryBound(to: UInt8.self)[3] > 50 } ?? false
    }
}
