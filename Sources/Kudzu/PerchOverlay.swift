import AppKit

/// Lies over everything on one display, click-through, and draws only along the top
/// edges of windows. It ends below the menu bar, so nothing ever covers a menu.
final class PerchWindow: NSWindow {
    let perchView: PerchView

    init(screen: NSScreen) {
        perchView = PerchView(screen: screen)
        super.init(contentRect: perchView.area, styleMask: .borderless, backing: .buffered, defer: false)
        isOpaque = false; backgroundColor = .clear; hasShadow = false
        ignoresMouseEvents = true; isReleasedWhenClosed = false
        level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue - 1) // a menu bar that hides itself slides over it
        collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle, .fullScreenNone]
        setFrame(perchView.area, display: false)
        contentView = perchView
    }
}

final class PerchView: NSView {
    private struct Strip { let layer: CALayer; var level: Double }
    /// The display without its menu bar. Global, bottom-left origin.
    let area: CGRect
    private let mainHeight: Double, pixelsPerPoint: Double
    private var strips: [Perch: Strip] = [:]
    private var falling: [Perch: CALayer] = [:]
    private var runner: (perch: Perch, layer: CALayer)?
    private var look: (Scene, ArtStyle)?
    var isRunning: Bool { runner != nil }

    init(screen: NSScreen) {
        area = CGRect(x: screen.frame.minX, y: screen.frame.minY, width: screen.frame.width, height: screen.visibleFrame.maxY - screen.frame.minY)
        mainHeight = Double(NSScreen.screens.first?.frame.height ?? screen.frame.height)
        pixelsPerPoint = screen.backingScaleFactor
        super.init(frame: CGRect(origin: .zero, size: area.size))
        wantsLayer = true
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    /// The part of an edge that's on this display. Not one right under the menu bar: there's no room on it.
    private func here(_ p: Perch) -> Perch? {
        let top = mainHeight - area.maxY
        guard p.y >= top + PerchPainter.above, p.y < top + area.height - 20 else { return nil }
        let l = max(p.left, area.minX), r = min(p.right, area.maxX)
        return r - l >= WindowTops.shortest ? Perch(window: p.window, left: l, right: r, y: p.y) : nil
    }

    private func local(_ p: Perch) -> CGPoint { pt(p.left - area.minX, mainHeight - p.y - area.minY) }

    /// `level` is how much has gathered on each edge. Whatever was on an edge that
    /// moved away falls off if `shaken` says so.
    func show(_ all: [(perch: Perch, level: Double)], scene: Scene, style: ArtStyle, shaken: Set<CGWindowID>, moving: Bool, falls: Bool = true) {
        if look.map({ $0 != (scene, style) }) ?? true { clear(); look = (scene, style) }
        let now = Dictionary(all.compactMap { a in here(a.perch).map { ($0, a.level) } }) { a, _ in a }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for (p, s) in strips where now[p] == nil {
            s.layer.removeFromSuperlayer(); strips[p] = nil
            if shaken.contains(p.window), s.level > 0, moving { shake(p, s.level, scene, style) }
        }
        for (p, l) in falling where now[p] == nil || !moving || !falls { l.removeFromSuperlayer(); falling[p] = nil }
        if let r = runner, now[r.perch] == nil || !moving { r.layer.removeFromSuperlayer(); runner = nil }
        for (p, level) in now {
            let old = strips[p]
            if old?.level != level {
                let l = old?.layer ?? CALayer(), o = local(p)
                l.frame = CGRect(x: o.x, y: o.y - PerchPainter.below, width: p.width, height: PerchPainter.above + PerchPainter.below)
                let art = level > 0 ? PerchPainter.strip(scene, width: p.width, level: level, seed: UInt32(truncatingIfNeeded: p.window) &* 2_654_435, style: style, scale: pixelsPerPoint) : nil
                if old != nil, moving {
                    let fade = CATransition(); fade.duration = 0.8; l.add(fade, forKey: "grow")
                }
                l.contents = art
                if old == nil { l.zPosition = 1; layer?.addSublayer(l) }
                strips[p] = Strip(layer: l, level: level)
            }
            if moving, falls, falling[p] == nil, let f = fall(p, scene, style) { layer?.insertSublayer(f, at: 0); falling[p] = f }
        }
        CATransaction.commit()
    }

    func clear() {
        layer?.sublayers?.forEach { $0.removeFromSuperlayer() }
        strips = [:]; falling = [:]; runner = nil; look = nil
    }

    // MARK: Falling

    /// Bits that come down and land on this edge, and don't go past it.
    private func fall(_ p: Perch, _ scene: Scene, _ style: ArtStyle) -> CALayer? {
        let drifts = BackdropPainter.drifts(scene, style), o = local(p), up = scene == .ocean
        let room = min(170, bounds.height - o.y)
        guard !drifts.isEmpty, room > 12 else { return nil }
        let all = CALayer(); all.frame = bounds
        var r = SeededRandom(UInt32.random(in: 1...9999))
        for _ in 0..<max(1, Int(p.width / 130)) {
            let d = r.pick(drifts), l = CALayer(), side = d.size * r.next(0.8, 1.2), x = o.x + r.next(8, p.width - 8), lean = r.next(-14, 14)
            l.contents = d.picture; l.bounds = CGRect(x: 0, y: 0, width: side, height: side); l.opacity = 0
            if style == .pixel { l.magnificationFilter = .nearest }
            let land = clamp(x + lean, o.x + 4, o.x + p.width - 4)
            // Down to the edge, a rest there while it melts in, and a wait before the next.
            let trip = room / (d.speed * r.next(0.9, 1.2)), total = trip + 1.2 + r.next(0.5, 7)
            let move = CAKeyframeAnimation(keyPath: "position")
            move.values = [pt(x, o.y + (up ? 0 : room)), pt((x + land) / 2 + r.next(-6, 6), o.y + room / 2), pt(land, o.y + (up ? room : 1))]
            move.keyTimes = [0, NSNumber(value: trip / 2 / total), NSNumber(value: trip / total)]
            let fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = [0, d.alpha, d.alpha, 0]
            fade.keyTimes = [0, 0.25 * trip / total, (up ? 0.8 * trip : trip + 0.6) / total, (up ? trip : trip + 1.2) / total].map { NSNumber(value: $0) }
            let g = CAAnimationGroup()
            g.animations = [move, fade]; g.duration = total; g.repeatCount = .infinity; g.timeOffset = r.next(0, total)
            l.add(g, forKey: "fall"); all.addSublayer(l)
        }
        return all
    }

    /// The window was moved: what lay on it tumbles off.
    private func shake(_ p: Perch, _ level: Double, _ scene: Scene, _ style: ArtStyle) {
        let picture = BackdropPainter.crumbs(scene, style), o = local(p), all = CALayer()
        guard !picture.isEmpty else { return }
        all.frame = bounds; all.zPosition = 2
        for _ in 0..<min(70, Int(p.width / 16 * (0.3 + level))) {
            let l = CALayer(), (image, size) = picture.randomElement()!, side = size * .random(in: 0.7...1.3), x = o.x + .random(in: 4...p.width - 4), drop = Double.random(in: 60...190), long = Double.random(in: 0.7...1.4)
            l.contents = image; l.bounds = CGRect(x: 0, y: 0, width: side, height: side); l.opacity = 0; l.position = pt(x, o.y)
            if style == .pixel { l.magnificationFilter = .nearest }
            let move = CAKeyframeAnimation(keyPath: "position"), dx = Double.random(in: -26...26), hop = Double.random(in: 2...12)
            move.values = (0...8).map { k in let q = Double(k) / 8; return pt(x + dx * q, o.y + hop * 4 * q * (1 - q) - drop * q * q) }
            let fade = CAKeyframeAnimation(keyPath: "opacity"); fade.values = [1, 1, 0]; fade.keyTimes = [0, 0.6, 1]
            let spin = CABasicAnimation(keyPath: "transform.rotation.z"); spin.byValue = Double.random(in: -5...5)
            let g = CAAnimationGroup(); g.animations = [move, fade, spin]; g.duration = long
            l.add(g, forKey: "drop"); all.addSublayer(l)
        }
        layer?.addSublayer(all)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { all.removeFromSuperlayer() }
    }

    // MARK: Running

    /// The widest edge someone could run along here, if any.
    var track: Perch? { strips.keys.filter { $0.width >= 220 }.randomElement() }

    /// Climbs up from behind the window, runs, stops to look round, runs on and ducks
    /// away, or jumps to the next window if it may, `hops` times at most. `from` is
    /// where it has just landed and which way it's going.
    func run(on p: Perch, scene: Scene, style: ArtStyle, hops: Int = 0, from: (x: Double, right: Bool)? = nil) {
        guard runner == nil, strips[p] != nil else { return }
        let ways: [Bool] = [true, false].shuffled().filter { hops > 0 && (from == nil || from?.right == $0) }
        let near = Array(strips.keys)
        var leap: (right: Bool, to: (perch: Perch, x: Double))?
        for way in ways where leap == nil { leap = WindowTops.leaps(from: p, right: way, to: near).first.map { (way, $0) } }
        let o = local(p), zoom = 0.85, w = PerchPainter.runnerSize.width * zoom, h = PerchPainter.runnerSize.height * zoom
        let (speed, hop, stride, much) = PerchPainter.gait(scene)
        let right: Bool = from?.right ?? leap?.right ?? Bool.random(), inset = 26.0
        // How far along it starts, counted from the end it runs from.
        let start: Double = from.map { right ? $0.x - p.left : p.right - $0.x } ?? inset
        let length = max(1, p.width - inset - start), stop = length * .random(in: 0.35...0.65)
        let climb = from == nil ? 0.3 : 0.0, duck = leap == nil ? 0.3 : 0.0, pause = length > 120 ? 1.9 : 0.0
        let legs = length / speed, total = climb + duck + legs + pause
        /// How far along and how high above the edge at a moment.
        func place(_ t: Double) -> (Double, Double, Bool) {
            if t < climb { return (0, -h * (1 - easeOut(t / climb)), false) }
            if duck > 0, t > total - duck { return (length, -h * easeOut((t - total + duck) / duck), false) }
            var q = (t - climb) * speed, still = false
            if q > stop { still = t - climb < stop / speed + pause; q = still ? stop : q - pause * speed }
            return (q, still ? 0 : hop * abs(sin(q / stride * .pi)), !still)
        }
        let n = max(2, Int(total * 30)), steps = (0...n).map { place(total * Double($0) / Double(n)) }
        // Nothing below the edge shows, as if it were behind the window.
        let box = CALayer(), animal = CALayer()
        box.frame = CGRect(x: o.x, y: o.y, width: p.width, height: h + 24); box.masksToBounds = true
        animal.bounds = CGRect(x: 0, y: 0, width: w, height: h)
        animal.position = pt(-200, -200)
        if right { animal.transform = CATransform3DMakeScale(-1, 1, 1) }
        let move = CAKeyframeAnimation(keyPath: "position")
        move.values = steps.map { x, y, _ in pt(right ? start + x : p.width - start - x, h / 2 - 4 * zoom + y) }
        let looks = Dictionary(uniqueKeysWithValues: PerchPainter.Pose.allCases.map { ($0, PerchPainter.runner(scene, $0, style: style, scale: zoom * pixelsPerPoint)) })
        let pose = CAKeyframeAnimation(keyPath: "contents")
        pose.values = steps.enumerated().compactMap { i, s in
            // Halfway through its stop it looks up.
            let halt = Double(i) / 30 - climb - stop / speed
            return looks[s.2 ? PerchPainter.pose(scene, strides: s.0 / stride) : (pause * 0.4..<pause * 0.85).contains(halt) ? .up : .stop] ?? nil
        }
        pose.calculationMode = .discrete
        // A waddle, or a lean into each hop.
        let sway = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        sway.values = steps.map { x, _, moving in moving ? much * sin(x / stride * .pi * (scene == .snow ? 1 : 2)) : 0 }
        let all = CAAnimationGroup()
        all.animations = [move, pose, sway]; all.duration = total
        animal.add(all, forKey: "run"); box.addSublayer(animal); layer?.addSublayer(box)
        runner = (p, box)
        DispatchQueue.main.asyncAfter(deadline: .now() + total) { [weak self] in
            box.removeFromSuperlayer()
            guard let self, self.runner?.layer === box else { return }
            self.runner = nil
            if let leap { self.leap(from: p, to: leap.to, right: right, scene: scene, style: style, hops: hops - 1) }
        }
    }

    /// Through the air to another window, if it's still there.
    private func leap(from p: Perch, to: (perch: Perch, x: Double), right: Bool, scene: Scene, style: ArtStyle, hops: Int) {
        guard strips[to.perch] != nil else { return }
        let zoom = 0.85, w = PerchPainter.runnerSize.width * zoom, h = PerchPainter.runnerSize.height * zoom, l = CALayer()
        let a = pt((right ? p.right - 26 : p.left + 26) - area.minX, local(p).y), z = pt(to.x - area.minX, local(to.perch).y)
        // High enough to clear the edge it's going to.
        let high = 34 + abs(z.y - a.y) * 0.5, long = 0.42 + hypot(z.x - a.x, z.y - a.y) / 900
        l.contents = PerchPainter.runner(scene, .run, style: style, scale: zoom * pixelsPerPoint); l.bounds = CGRect(x: 0, y: 0, width: w, height: h); l.position = pt(-200, -200); l.zPosition = 3
        if right { l.transform = CATransform3DMakeScale(-1, 1, 1) }
        let move = CAKeyframeAnimation(keyPath: "position")
        move.values = (0...24).map { let q = Double($0) / 24; return pt(a.x + (z.x - a.x) * q, a.y + (z.y - a.y) * q + high * 4 * q * (1 - q) + h / 2 - 4 * zoom) }
        move.duration = long
        l.add(move, forKey: "leap"); layer?.addSublayer(l)
        runner = (to.perch, l)
        DispatchQueue.main.asyncAfter(deadline: .now() + long) { [weak self] in
            l.removeFromSuperlayer()
            guard let self, self.runner?.layer === l else { return }
            self.runner = nil
            self.run(on: to.perch, scene: scene, style: style, hops: hops, from: (to.x, right))
        }
    }
}

/// Watches where windows are, and lets things settle on the ones that keep still.
final class PerchKeeper {
    private struct Rest { var frame: CGRect; var since: Date }
    private var windows: [PerchWindow] = []
    private var rests: [CGWindowID: Rest] = [:]
    private var timer: Timer?, dragMonitor: Any?, lastLook = Date.distantPast
    private var look: (scene: Scene, style: ArtStyle, effects: Effects)?, world = World()

    /// How much has gathered after lying still for so many seconds.
    static func level(after seconds: Double) -> Double {
        // For testing: open … --args -settleSeconds 5
        let fast = UserDefaults.standard.double(forKey: "settleSeconds"), full = fast > 0 ? fast : 240
        return [(0.015, 0.25), (0.12, 0.45), (0.35, 0.7), (1, 1)].last { seconds >= full * $0.0 }?.1 ?? 0
    }

    private var resting = false

    /// Nobody's looking while the screen is asleep or locked.
    func rest(_ on: Bool) {
        guard on != resting else { return }
        resting = on
        guard look != nil else { return }
        if on { stop() } else { start(); check() }
    }

    /// nil turns it off.
    func show(_ new: (scene: Scene, style: ArtStyle, effects: Effects)?, world: World = World()) {
        look = new; self.world = world.only(new?.effects ?? .all)
        guard new != nil else { return stop() }
        guard !resting else { return }
        if timer == nil { start() }
        check()
    }

    func screensChanged() { if look != nil, !resting { stop(); start(); check() } }

    private func start() {
        windows = NSScreen.screens.map { PerchWindow(screen: $0) }
        windows.forEach { $0.orderFrontRegardless() }
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in self?.check() }
        timer.tolerance = 0.1
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        // Look again at once while something is being dragged.
        dragMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDragged, .leftMouseUp]) { [weak self] _ in
            guard let self, Date().timeIntervalSince(self.lastLook) > 0.05 else { return }
            self.check()
        }
    }

    private func stop() {
        timer?.invalidate(); timer = nil
        dragMonitor.map(NSEvent.removeMonitor); dragMonitor = nil
        windows.forEach { $0.orderOut(nil) }; windows = []; rests = [:]
    }

    /// Like the ground, it all rests when the Mac needs to.
    var canMove: Bool { !world.thirsty && !world.hot && !ProcessInfo.processInfo.isLowPowerModeEnabled && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    private func check() {
        guard let look else { return }
        lastLook = Date()
        let screens = NSScreen.screens.map(\.frame.size)
        let open = WindowTops.openWindows(largest: CGSize(width: screens.map(\.width).min() ?? 1000, height: screens.map(\.height).min() ?? 700))
        let shaken = settle(open, now: lastLook)
        let perches = WindowTops.perches(open).compactMap { p -> (Perch, Double)? in
            guard let rest = rests[p.window] else { return nil }
            let still = lastLook.timeIntervalSince(rest.since)
            // Nothing is drawn on a window that's on the move.
            return still < 0.4 ? nil : (p, look.effects.contains(.settle) ? Self.level(after: still) : 0)
        }
        for w in windows { w.perchView.show(perches, scene: look.scene, style: look.style, shaken: shaken, moving: canMove, falls: look.effects.contains(.land)) }
    }

    /// Notes which windows moved, and returns them.
    private func settle(_ open: [OpenWindow], now: Date) -> Set<CGWindowID> {
        var moved: Set<CGWindowID> = []
        let ordinary = open.filter(\.ordinary), ids = Set(ordinary.map(\.id))
        rests = rests.filter { ids.contains($0.key) }
        for w in ordinary {
            if let old = rests[w.id], old.frame.origin == w.frame.origin, old.frame.width == w.frame.width { continue }
            if rests[w.id] != nil { moved.insert(w.id) }
            rests[w.id] = Rest(frame: w.frame, since: now)
        }
        return moved
    }

    /// Sends the visitor along a window. False if there's nowhere to run.
    func run() -> Bool {
        guard let look, look.effects.contains(.run), canMove, let place = windows.compactMap({ w in w.perchView.track.map { (w.perchView, $0) } }).randomElement() else { return false }
        place.0.run(on: place.1, scene: look.scene, style: look.style, hops: look.effects.contains(.hop) ? 3 : 0)
        return true
    }
}
