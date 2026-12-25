import AppKit

/// The animals that live on the ground of one display. Mostly they sit; now and then
/// one strolls, eats or looks about. Between acts nothing runs but one timer each.
final class Residents {
    enum Act { case rest, walk, busy }

    final class One {
        /// `layer` is where it is and which way it faces, `body` what it looks like.
        let layer = CALayer(), body = CALayer(), zoom, down: Double
        fileprivate(set) var x: Double, right = false, act = Act.rest
        fileprivate var next: DispatchWorkItem?, noticed = Date.distantPast, watching = Date.distantPast
        fileprivate var meal: Food?
        /// When it goes back to sleep, if it was woken.
        fileprivate var bedtime: Date?

        fileprivate init(x: Double, zoom: Double, down: Double) { self.x = x; self.zoom = zoom; self.down = down }
    }

    final class Food {
        let layer = CALayer(), x: Double
        fileprivate var claimed = false
        fileprivate init(x: Double) { self.x = x }
    }

    private weak var home: Backdrop?
    private(set) var food: [Food] = []
    static let most = 6
    private lazy var meal = home.flatMap { $0.lit(SproutPainter.food($0.scene, style: $0.style, scale: $0.pixelsPerPoint)) }
    private(set) var list: [One] = []
    /// Where they can go without walking over an icon or its name.
    private(set) var spans: [ClosedRange<Double>] = []
    private(set) var isMoving = false
    private lazy var looks = Dictionary(uniqueKeysWithValues: PerchPainter.Pose.allCases.compactMap { p in picture(p).map { (p, $0) } })
    // For testing: open … --args -restless YES
    static var restless = UserDefaults.standard.bool(forKey: "restless")

    init(_ home: Backdrop) {
        self.home = home
        // At night they're one sleeping animal, until someone wakes it.
        guard !home.isNight || !home.effects.contains(.sleeper) else { return }
        add(x: home.size.width * 0.36, zoom: 1, down: 8)
        if home.size.width >= 1000 { add(x: home.size.width * 0.58, zoom: 0.72, down: 13) }
    }

    deinit { list.forEach { $0.next?.cancel() } }

    @discardableResult
    private func add(x: Double, zoom: Double, down: Double) -> One {
        let one = One(x: x, zoom: zoom, down: down), w = PerchPainter.runnerSize.width * zoom, h = PerchPainter.runnerSize.height * zoom
        for l in [one.layer, one.body] { l.anchorPoint = CGPoint(x: 0.5, y: 0); l.bounds = CGRect(x: 0, y: 0, width: w, height: h) }
        one.body.position = pt(w / 2, 0); one.body.contents = looks[.stop]
        one.layer.zPosition = down
        one.layer.addSublayer(one.body); home?.planted.addSublayer(one.layer); list.append(one)
        return one
    }

    private func picture(_ pose: PerchPainter.Pose) -> CGImage? {
        guard let home else { return nil }
        return home.lit(PerchPainter.runner(home.scene, pose, style: home.style, scale: home.pixelsPerPoint))
    }

    // MARK: Where they are

    private func spot(_ one: One, _ x: Double) -> CGPoint { pt(x, max(0, (home?.surface(x) ?? 0) - one.down) - 3) }

    /// The icons, or the ground, changed.
    func place() {
        clearFood()
        guard let home else { return }
        spans = home.spans()
        for one in list {
            halt(one)
            let near = spans.map { min($0.upperBound, max($0.lowerBound, one.x)) }.min { abs($0 - one.x) < abs($1 - one.x) }
            if let near { one.x = near }
            still { one.layer.isHidden = near == nil; one.layer.position = spot(one, one.x) }
            if isMoving { rest(one) }
        }
    }

    /// Carries on where the same animals were before the light or the weather changed.
    func take(over old: Residents?) {
        for (one, was) in zip(list, old?.list ?? []) { one.x = was.layer.presentation().map { $0.position.x } ?? was.x; face(one, right: was.right) }
        place()
    }

    func one(at p: CGPoint) -> Int? {
        list.lastIndex { one in
            guard !one.layer.isHidden else { return false }
            let f = (one.layer.presentation() ?? one.layer).frame
            return f.insetBy(dx: f.width * 0.2, dy: 2).contains(p)
        }
    }

    // MARK: What they do

    func setMoving(_ on: Bool) {
        guard on != isMoving else { return }
        isMoving = on
        for one in list { halt(one); if on { rest(one) } }
    }

    /// Everything it was doing stops where it is.
    private func halt(_ one: One) {
        one.next?.cancel(); one.next = nil
        one.meal?.claimed = false; one.meal = nil
        if one.act == .walk, let p = one.layer.presentation() { one.x = p.position.x }
        one.act = .rest
        still {
            one.layer.removeAllAnimations(); one.body.removeAllAnimations()
            one.layer.position = spot(one, one.x); one.body.contents = looks[home?.world.hot == true ? .blink : .stop]
        }
    }

    private func after(_ seconds: Double, _ one: One, _ body: @escaping (Residents, One) -> Void) {
        one.next?.cancel()
        let work = DispatchWorkItem { [weak self, weak one] in if let self, let one, self.isMoving { body(self, one) } }
        one.next = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    private func still(_ body: () -> Void) { CATransaction.begin(); CATransaction.setDisableActions(true); body(); CATransaction.commit() }
    private func show(_ one: One, _ pose: PerchPainter.Pose) { still { one.body.contents = looks[pose] } }
    private func face(_ one: One, right: Bool) {
        one.right = right
        still { one.layer.transform = right ? CATransform3DMakeScale(-1, 1, 1) : CATransform3DIdentity }
    }

    /// Sits a while, blinking, then finds something to do.
    private func rest(_ one: One, blinks: Int = .random(in: 1...3)) {
        one.act = .rest
        show(one, .stop)
        after(Self.restless ? 0.5 : .random(in: 1.4...4.5), one) { me, one in
            if let t = one.bedtime, Date() > t { return me.sleep(one) }
            guard blinks > 0 else { return me.act(one) }
            me.show(one, .blink)
            me.after(0.14, one) { $0.rest($1, blinks: blinks - 1) }
        }
    }

    private func act(_ one: One) {
        if fetch(one) { return }
        switch Double.random(in: 0..<1) {
        case ..<0.5: stroll(one)
        case ..<0.78: eat(one)
        default: lookAbout(one)
        }
    }

    private func stroll(_ one: One) {
        guard let home, let span = spans.first(where: { $0.contains(one.x) }) else { return rest(one) }
        // Not onto somebody else's toes.
        let goals = (0..<8).map { _ in one.x + .random(in: 70...360) * (Bool.random() ? 1 : -1) }
        guard let goal = goals.first(where: { g in span.contains(g) && !list.contains { $0 !== one && abs($0.x - g) < 60 } }) else { return lookAbout(one) }
        if home.scene == .snow, abs(goal - one.x) > 160, .random(in: 0..<3) == 0 { return slide(one, to: goal) }
        walk(one, to: goal, hurry: 0.55)
    }

    private func walk(_ one: One, to goal: Double, hurry: Double, then: @escaping (Residents, One) -> Void = { $0.rest($1) }) {
        guard let home else { return }
        let g = PerchPainter.gait(home.scene), from = one.x, long = abs(goal - from), stride = g.stride * one.zoom * (0.6 + 0.4 * hurry), seconds = long / (g.speed * hurry * (0.4 + 0.6 * one.zoom))
        guard long > 1 else { return then(self, one) }
        let n = max(2, Int(seconds * 24)), hop = g.hop * one.zoom * (0.4 + 0.6 * hurry), steps = (0...n).map { long * Double($0) / Double(n) }
        face(one, right: goal > from)
        one.act = .walk; one.x = goal
        let move = CAKeyframeAnimation(keyPath: "position"), pose = CAKeyframeAnimation(keyPath: "contents"), sway = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        move.values = steps.map { q in
            let p = spot(one, from + (goal > from ? q : -q))
            return pt(p.x, p.y + hop * abs(sin(q / stride * .pi)))
        }
        pose.values = steps.compactMap { looks[PerchPainter.pose(home.scene, strides: $0 / stride)] }; pose.calculationMode = .discrete
        sway.values = steps.map { g.sway * 0.7 * sin($0 / stride * .pi * (home.scene == .snow ? 1 : 2)) }
        for a in [move, pose, sway] { a.duration = seconds }
        still { one.layer.position = spot(one, goal); one.body.contents = looks[.stop] }
        one.layer.add(move, forKey: "walk"); one.body.add(pose, forKey: "pose"); one.body.add(sway, forKey: "sway")
        after(seconds, one, then)
    }

    /// Penguins would rather go on their bellies.
    private func slide(_ one: One, to goal: Double) {
        let from = one.x, seconds = abs(goal - from) / 150 + 0.5, n = 40
        face(one, right: goal > from)
        one.act = .walk; one.x = goal
        let move = CAKeyframeAnimation(keyPath: "position"), lie = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        move.values = (0...n).map { spot(one, from + (goal - from) * easeOut(Double($0) / Double(n) * 0.85) / easeOut(0.85)) }
        // The body turns about its feet, facing left.
        lie.values = [0, 1.45, 1.45, 0]; lie.keyTimes = [0, 0.14, 0.86, 1]
        for a in [move, lie] { a.duration = seconds }
        still { one.layer.position = spot(one, goal); one.body.contents = looks[.stop] }
        one.layer.add(move, forKey: "walk"); one.body.add(lie, forKey: "sway")
        home?.toss(from: spot(one, from), count: 8, power: 0.7)
        after(seconds, one) { $0.rest($1) }
    }

    private func eat(_ one: One) {
        one.act = .busy
        let bites = Int.random(in: 8...14), a = CAKeyframeAnimation(keyPath: "contents")
        a.values = [PerchPainter.Pose.eat, .chew].compactMap { looks[$0] }; a.calculationMode = .discrete
        a.duration = 0.34; a.repeatCount = Float(bites)
        one.body.add(a, forKey: "pose")
        after(0.34 * Double(bites), one) { $0.rest($1) }
    }

    // MARK: Feeding

    /// Whether anyone is up and about to eat.
    var canEat: Bool { isMoving && home?.effects.contains(.feed) == true && list.contains { !$0.layer.isHidden } }

    /// Something to eat drops from `p`. Whoever is nearest comes for it.
    func drop(from p: CGPoint) {
        guard let home, canEat, food.count < Self.most, let x = spans.map({ min($0.upperBound, max($0.lowerBound, p.x)) }).min(by: { abs($0 - p.x) < abs($1 - p.x) }) else { return }
        let f = Food(x: x), l = f.layer, y = max(0, home.surface(x) - 14) - 2, high: Double = max(40, p.y - y)
        l.contents = meal; l.anchorPoint = CGPoint(x: 0.5, y: 0); l.bounds = CGRect(x: 0, y: 0, width: 20, height: 20); l.position = pt(x, y); l.zPosition = 20
        let fall = CAKeyframeAnimation(keyPath: "position")
        fall.duration = 0.75
        fall.values = (0...20).map { k -> CGPoint in   // down, and one small bounce
            let q = Double(k) / 20, down = min(1, q / 0.6)
            let up: Double = q < 0.6 ? high * (1 - down * down) : hop(q, from: 0.6, to: 1, high: 12)
            return pt(p.x + (x - p.x) * down, y + up)
        }
        l.add(fall, forKey: "fall")
        home.planted.addSublayer(l); food.append(f)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in self?.tempt() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 90) { [weak self, weak f] in if let self, let f, !f.claimed { self.remove(f) } }
    }

    private func remove(_ f: Food) { f.layer.removeFromSuperlayer(); food.removeAll { $0 === f } }
    private func clearFood() { food.forEach { $0.layer.removeFromSuperlayer() }; food = [] }

    /// Whoever isn't at a meal already may go, the nearest first.
    private func tempt() {
        guard isMoving else { return }
        for f in food where !f.claimed {
            let idle = list.filter { $0.meal == nil && $0.act != .busy && !$0.layer.isHidden }
            guard let one = idle.min(by: { abs(($0.layer.presentation() ?? $0.layer).position.x - f.x) < abs(($1.layer.presentation() ?? $1.layer).position.x - f.x) }) else { return }
            halt(one)
            if !fetch(one) { rest(one) }
        }
    }

    /// Goes to the nearest thing to eat, if there's any it can reach.
    private func fetch(_ one: One) -> Bool {
        guard let span = spans.first(where: { $0.contains(one.x) }), let f = food.filter({ !$0.claimed && span.contains($0.x) }).min(by: { abs($0.x - one.x) < abs($1.x - one.x) }) else { return false }
        f.claimed = true; one.meal = f
        // It stops with its mouth over it.
        let right = f.x > one.x, reach = 13 * one.zoom, goal = min(span.upperBound, max(span.lowerBound, f.x + (right ? -reach : reach)))
        walk(one, to: goal, hurry: 0.9) { me, one in
            me.face(one, right: right)
            one.meal = nil; me.remove(f)
            me.eat(one)
        }
        return true
    }

    private func lookAbout(_ one: One) {
        one.act = .busy
        show(one, .up)
        after(1.3, one) { me, one in
            me.show(one, .stop); me.face(one, right: !one.right)
            me.after(1.1, one) { me, one in me.show(one, .up); me.after(1.2, one) { $0.rest($1) } }
        }
    }

    // MARK: You

    /// The pointer moved. Whoever is near and not busy turns to look at it.
    func notice(_ p: CGPoint) {
        guard isMoving else { return }
        for one in list where one.act == .rest && !one.layer.isHidden {
            let dx = p.x - one.x, dy = p.y - one.layer.position.y
            guard abs(dx) < 260, dy > -60, dy < 300, abs(dx) > 14 || dy > 40 else { continue }
            // It loses interest after a few seconds, and has a life to get on with.
            let watched = Date().timeIntervalSince(one.watching)
            if watched > 20 { one.watching = Date() } else if watched > 5 { continue }
            guard one.right != (dx > 0) || Date().timeIntervalSince(one.noticed) > 0.6 else { continue }
            one.noticed = Date()
            face(one, right: dx > 0); show(one, dy > 60 ? .up : .stop)
            after(.random(in: 1.8...3), one) { $0.rest($1, blinks: 1) }
        }
    }

    /// Clicked: it jumps, and either makes off or stays to see who that was.
    func poke(_ i: Int, from p: CGPoint) {
        guard let home, list.indices.contains(i) else { return }
        let one = list[i]
        halt(one)
        guard isMoving else { return face(one, right: !one.right) }
        one.act = .busy
        face(one, right: p.x > one.x); show(one, .up)
        let jump = CAKeyframeAnimation(keyPath: "position.y")
        jump.isAdditive = true; jump.duration = 0.5
        jump.values = (0...12).map { let q = Double($0) / 12; return 30 * one.zoom * 4 * q * (1 - q) }
        one.layer.add(jump, forKey: "jump")
        home.toss(from: one.layer.position, count: 6, power: 0.7)
        after(0.55, one) { me, one in
            let away = one.x + .random(in: 140...300) * (p.x > one.x ? -1 : 1)
            guard Bool.random(), let span = me.spans.first(where: { $0.contains(one.x) }) else { return me.after(0.8, one) { $0.rest($1) } }
            me.walk(one, to: min(span.upperBound, max(span.lowerBound, away)), hurry: 1.1) { me, one in
                me.face(one, right: !one.right); me.rest(one)   // turns round to look
            }
        }
    }

    /// Someone woke the one asleep. It's up for a minute or so.
    func woke(at x: Double) {
        guard let home else { return }
        let one = add(x: x, zoom: 1, down: 9)
        one.bedtime = Date().addingTimeInterval(Self.restless ? 2 : .random(in: 60...100))
        still { one.layer.position = spot(one, x) }
        poke(list.count - 1, from: pt(x + (x > home.size.width / 2 ? 1 : -1), 0))
    }

    private func sleep(_ one: One) {
        one.next?.cancel()
        list.removeAll { $0 === one }
        one.layer.removeFromSuperlayer()
        home?.fallAsleep(at: one.x)
    }
}
