import AppKit

/// A rare find that turned up on this display, and what happens when it's clicked.
extension Backdrop {
    struct Visit { let find: Find, layer: CALayer, x: Double, counts: Bool }

    /// Puts one on the ground, if there's room where `seen` says someone can see it.
    /// One that doesn't count is only a preview.
    func offer(_ find: Find, counts: Bool = true, stay: Double = 90, seen: (CGPoint) -> Bool = { _ in true }) -> Bool {
        guard effects.contains(.finds), isMoving, !world.hot, visit == nil else { return false }
        let spots = spans().flatMap { s in Array(Swift.stride(from: s.lowerBound + 12, through: max(s.lowerBound + 12, s.upperBound - 12), by: 24)) }.shuffled()
        let crowd = residents?.list.filter { !$0.layer.isHidden }.map(\.x) ?? []
        guard let x = spots.first(where: { x in !crowd.contains { abs($0 - x) < 70 } && seen(pt(x, surface(x) + 20)) }) else { return false }
        let l = CALayer()
        l.contents = lit(FindPainter.picture(find, style: style, scale: pixelsPerPoint))
        l.anchorPoint = CGPoint(x: 0.5, y: 0); l.bounds = CGRect(origin: .zero, size: FindPainter.size); l.zPosition = 6
        l.position = findSpot(x)
        planted.addSublayer(l)
        visit = Visit(find: find, layer: l, x: x, counts: counts)
        if !calm {
            let grow = CASpringAnimation(keyPath: "transform.scale")
            grow.fromValue = 0.05; grow.toValue = 1; grow.damping = 11; grow.stiffness = 130; grow.duration = grow.settlingDuration
            l.add(grow, forKey: "grow")
            liven(true)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + stay) { [weak self, weak l] in if let self, let l, self.visit?.layer === l { self.endVisit() } }
        return true
    }

    private func findSpot(_ x: Double) -> CGPoint { pt(x, max(0, surface(x) - 6) - 3) }

    /// The ground or the icons changed: it stays put, or goes if something is on top of it now.
    func placeVisit() {
        guard let v = visit else { return }
        if spans().contains(where: { $0.contains(v.x) }) { v.layer.position = findSpot(v.x) } else { v.layer.removeFromSuperlayer(); visit = nil }
    }

    /// It twinkles, so it's noticed, and an animal shifts about a little.
    func liven(_ on: Bool) {
        guard let v = visit else { return }
        v.layer.sublayers?.forEach { $0.removeFromSuperlayer() }; v.layer.removeAnimation(forKey: "breathe")
        guard on else { return }
        let light = FindPainter.sparkle(style: style), size = FindPainter.size
        for (i, (x, y)) in [(0.2, 0.62), (0.82, 0.5), (0.6, 0.86)].enumerated() {
            let l = CALayer(), a = CAKeyframeAnimation(keyPath: "opacity"), g = CAKeyframeAnimation(keyPath: "transform.scale"), all = CAAnimationGroup()
            l.contents = light; l.bounds = CGRect(x: 0, y: 0, width: 13, height: 13); l.position = pt(size.width * x, size.height * y); l.opacity = 0
            a.values = [0, 1, 0, 0]; g.values = [0.3, 1, 0.3, 0.3]
            for k in [a, g] { k.keyTimes = [0, 0.12, 0.24, 1] }
            all.animations = [a, g]; all.duration = 2.7; all.timeOffset = 0.9 * Double(i); all.repeatCount = .infinity
            l.add(all, forKey: "twinkle"); v.layer.addSublayer(l)
        }
        guard v.find.isAlive else { return }
        let b = CAKeyframeAnimation(keyPath: "transform.scale.y")
        b.values = [1, 1.035, 1, 1, 1.06, 0.97, 1]; b.keyTimes = [0, 0.2, 0.4, 0.8, 0.86, 0.93, 1]; b.duration = 3.4; b.repeatCount = .infinity
        v.layer.add(b, forKey: "breathe")
    }

    /// Clicked.
    func takeFind() {
        guard let v = visit else { return }
        let new = v.counts && onFind(v.find), top = pt(v.x, v.layer.position.y + 40)
        liven(false)
        if !calm, let light = FindPainter.sparkle(style: style) {
            for i in 0..<14 {
                let a = Double(i) / 14 * 2 * .pi, far = Double.random(in: 44...86)
                fly(light, .random(in: 9...16), seconds: .random(in: 0.7...1.2), (0...8).map { let q = easeOut(Double($0) / 8); return pt(top.x + cos(a) * far * q, top.y + sin(a) * far * q) })
            }
            let jump = CAKeyframeAnimation(keyPath: "position.y")
            jump.isAdditive = true; jump.duration = 0.55; jump.values = (0...12).map { let q = Double($0) / 12; return 26 * 4 * q * (1 - q) }
            v.layer.add(jump, forKey: "jump")
        }
        say(new ? "\(v.find.name) added to your Journal" : v.find.name, at: pt(v.x, v.layer.position.y + 92))
        endVisit(after: 1.1)
    }

    private func endVisit(after wait: Double = 0) {
        guard let l = visit?.layer else { return }
        visit = nil
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 1; fade.toValue = 0; fade.duration = 0.7; fade.beginTime = CACurrentMediaTime() + wait; fade.fillMode = .both; fade.isRemovedOnCompletion = false
        flying(l, fade, wait + 0.7)
    }

    private func say(_ words: String, at p: CGPoint) {
        let text = CATextLayer(), box = CALayer(), font = NSFont.systemFont(ofSize: 13, weight: .semibold)
        let line = NSAttributedString(string: words, attributes: [.font: font, .foregroundColor: NSColor.white]), w = ceil(line.size().width) + 22, h = 26.0
        box.bounds = CGRect(x: 0, y: 0, width: w, height: h); box.cornerRadius = h / 2; box.backgroundColor = .rgb(20, 28, 36, 0.82)
        box.position = pt(clamp(p.x, w / 2 + 8, max(w / 2 + 8, size.width - w / 2 - 8)), p.y)
        text.string = line; text.contentsScale = pixelsPerPoint; text.alignmentMode = .center
        text.frame = CGRect(x: 0, y: (h - ceil(line.size().height)) / 2, width: w, height: ceil(line.size().height))
        box.addSublayer(text); front.addSublayer(box)
        let fade = CAKeyframeAnimation(keyPath: "opacity")
        fade.values = [0, 1, 1, 0]; fade.keyTimes = [0, 0.06, 0.85, 1]; fade.duration = 3.2
        box.opacity = 0
        flying(box, fade, 3.2)
    }
}
