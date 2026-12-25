import AppKit

/// The growth on one icon. Frame is global, top-left origin.
struct PlantItem: Equatable {
    let id: String
    let frame: CGRect
    let days: Int
    let style: ArtStyle
    var scene = Scene.jungle
    let plant: Plant

    static func == (a: PlantItem, b: PlantItem) -> Bool {
        a.id == b.id && a.frame == b.frame && a.days == b.days && a.style == b.style && a.scene == b.scene && a.plant === b.plant
    }

    /// Icon points per art point; art is drawn for a 64-point icon.
    var zoom: Double { frame.width / 64 }
}

/// A transparent window that sits just above the desktop icons and below every
/// normal window. One per display. Clicks go through it to Finder, except on the
/// ground (see GroundPlay).
final class OverlayWindow: NSPanel {
    let overlayView: OverlayView

    init(screen: NSScreen) {
        overlayView = OverlayView(screen: screen)
        super.init(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        setFrame(screen.frame, display: false)
        contentView = overlayView
    }

    // Playing on the desktop never takes the keyboard from another app.
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// One layer per overgrown icon. Layers hold finished pictures, so nothing is
/// redrawn unless a plant changes or something is being animated.
final class OverlayView: NSView {
    enum Act {
        case bloom(squirrel: Bool)
        case peek
    }
    private struct Performance {
        let act: Act, item: PlantItem, layer: CALayer, start: CFTimeInterval, duration: TimeInterval
    }

    private let screenFrame: CGRect
    private let mainHeight: CGFloat
    private let pixelsPerPoint: CGFloat
    private var layers: [String: CALayer] = [:]
    private var performances: [Performance] = []
    private var timer: Timer?
    private var backdrop: Backdrop?
    var isMoving: Bool { backdrop?.isMoving ?? false }
    /// How high the Dock reaches.
    private let floor: Double
    private lazy var garden = Garden(store: .standard, display: display, before: "\(Int(bounds.width))x\(Int(bounds.height))")
    /// Tells two displays of the same size apart.
    private let display: String

    // Playing with the ground
    var visitors = true
    /// Called with whether the pointer is still on something to play with.
    var onPointer: (() -> Void)?
    var groundMenu: (() -> NSMenu)?
    var onFind: (Find) -> Bool = { _ in false }
    private var pointer: CGPoint?, menuPoint: CGPoint?
    private var partyUntil: Date?

    init(screen: NSScreen) {
        screenFrame = screen.frame
        mainHeight = NSScreen.screens.first?.frame.height ?? screen.frame.height
        pixelsPerPoint = screen.backingScaleFactor
        let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
        display = id.flatMap { CGDisplayCreateUUIDFromDisplayID($0)?.takeRetainedValue() }.map { CFUUIDCreateString(nil, $0) as String } ?? ""
        floor = max(0, screen.visibleFrame.minY - screen.frame.minY)
        super.init(frame: CGRect(origin: .zero, size: screen.frame.size))
        wantsLayer = true
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    deinit { timer?.invalidate() }

    var items: [PlantItem] = [] {
        didSet { if items != oldValue { update(from: oldValue) } }
    }

    private func update(from old: [PlantItem]) {
        let before = Dictionary(old.map { ($0.id, $0) }) { $1 }
        let now = Dictionary(items.map { ($0.id, $0) }) { $1 }
        withoutAnimation {
            for (id, layer) in layers where now[id] == nil { layer.removeFromSuperlayer(); layers[id] = nil }
            for item in now.values where item != before[item.id] || layers[item.id] == nil {
                let layer = layers[item.id] ?? addLayer()
                layers[item.id] = layer
                place(layer, item)
                // Dragging an icon only moves its plant.
                let was = before[item.id]
                let sameArt = was.map { $0.plant === item.plant && $0.days == item.days && $0.style == item.style && $0.scene == item.scene && $0.zoom == item.zoom } ?? false
                if !sameArt || layer.contents == nil { layer.contents = isOnScreen(item) ? picture(item) : nil }
            }
        }
    }

    // MARK: Scenery

    /// nil icons means no scenery at all.
    func setBackdrop(_ icons: [BackdropIcon]?, scene: Scene, style: ArtStyle, world: World = World(), effects: Effects = .all) {
        let was = backdrop, world = world.only(effects)
        withoutAnimation {
            if icons == nil || backdrop?.world != world || backdrop?.effects != effects || backdrop?.scene != scene || backdrop?.style != style {
                backdrop.map { old in
                    // The light changes slowly; a new scenery comes at once.
                    if icons != nil, old.scene == scene, old.style == style, old.effects == effects, isMoving { fadeOut(old) } else { old.back.removeFromSuperlayer(); old.front.removeFromSuperlayer() }
                }
                backdrop = nil
            }
            guard let icons else { return }
            let shown = backdrop ?? Backdrop(scene, style, size: bounds.size, floor: floor, pixelsPerPoint: pixelsPerPoint, garden: garden, world: world, effects: effects)
            shown.show(icons, place: local)
            shown.onFind = onFind
            if backdrop == nil, let was, was.scene == scene { shown.residents?.take(over: was.residents) }
            if backdrop == nil { layer?.addSublayer(shown.back); layer?.addSublayer(shown.front); backdrop = shown }
        }
        updateMotion()
        if let was, let now = backdrop, was !== now, was.scene == now.scene, was.style == now.style, was.world.thirsty, !now.world.thirsty { now.perk(from: was.world) }
    }

    private func fadeOut(_ old: Backdrop) {
        old.setMoving(false)
        for l in [old.back, old.front] {
            let a = CABasicAnimation(keyPath: "opacity")
            a.fromValue = 1; a.toValue = 0; a.duration = 1.5; a.fillMode = .forwards; a.isRemovedOnCompletion = false
            l.add(a, forKey: "leave")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { old.back.removeFromSuperlayer(); old.front.removeFromSuperlayer() }
    }

    /// The charger was plugged in.
    func perk() { if isMoving, let b = backdrop { b.perk(from: b.world) } }

    /// Waits a while for the desktop to be seen.
    func party() { partyUntil = Date().addingTimeInterval(600); updateMotion() }

    /// Things only move while the desktop can be seen, and not when macOS is asked
    /// to save power or keep still.
    func updateMotion(visible: Bool? = nil) {
        // For recording: open … --args -moveUnseen YES
        let seen = visible ?? window?.occlusionState.contains(.visible) ?? false || UserDefaults.standard.bool(forKey: "moveUnseen")
        withoutAnimation {
            backdrop?.setMoving(seen && !ProcessInfo.processInfo.isLowPowerModeEnabled
                && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion && !(backdrop?.world.thirsty ?? false))
        }
        if isMoving, let until = partyUntil {
            partyUntil = nil
            if Date() < until { DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.backdrop?.party() } }
        }
    }

    // MARK: Playing with the ground

    /// Whether there's something to play with at this point on the screen.
    func isPlayable(at screenPoint: CGPoint) -> Bool {
        guard screenFrame.contains(screenPoint) else { return false }
        return backdrop?.target(at: pt(screenPoint.x - screenFrame.minX, screenPoint.y - screenFrame.minY)) != nil
    }

    /// Puts a rare find where someone can see it. False if that's nowhere.
    func offer(_ find: Find, counts: Bool, stay: Double) -> Bool {
        guard isMoving || window?.occlusionState.contains(.visible) ?? false else { return false }
        return backdrop?.offer(find, counts: counts, stay: stay) { p in !counts || IconHitTest.isDesktop(NSPoint(x: p.x + self.screenFrame.minX, y: p.y + self.screenFrame.minY)) } ?? false
    }

    var canFeed: Bool { backdrop?.residents?.canEat ?? false }
    /// Drops a little food where the menu was opened, or else among the animals.
    func feed() {
        guard let b = backdrop, let r = b.residents else { return }
        let x = menuPoint?.x ?? r.list.first?.x ?? bounds.midX
        menuPoint = nil
        for i in 0..<3 {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.18) { [weak r] in r?.drop(from: pt(x + Double(i - 1) * 34, b.surface(clamp(x, 0, b.size.width)) + 60)) }
        }
    }

    var hasGarden: Bool { !(backdrop.map { $0.garden[$0.scene].isEmpty } ?? true) }
    func clearGarden() { if let b = backdrop { b.garden.clear(b.scene); b.showSprouts() } }
    var canRestoreGarden: Bool { backdrop.map { $0.garden.canRestore($0.scene) } ?? false }
    func restoreGarden() { if let b = backdrop { b.garden.restore(b.scene); b.showSprouts() } }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways], owner: self))
    }

    override func mouseMoved(with event: NSEvent) { moved(event) }
    override func mouseDragged(with event: NSEvent) { moved(event) }
    override func mouseExited(with event: NSEvent) { pointer = nil }
    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        pointer = p
        backdrop?.press(at: p, visitors: visitors, again: event.clickCount > 1)
    }
    override func menu(for event: NSEvent) -> NSMenu? { menuPoint = convert(event.locationInWindow, from: nil); return groundMenu?() }

    func canBrush(at screenPoint: CGPoint) -> Bool {
        screenFrame.contains(screenPoint) && backdrop?.canBrush(at: pt(screenPoint.x - screenFrame.minX, screenPoint.y - screenFrame.minY)) ?? false
    }

    /// The pointer is somewhere on the screen, maybe near an animal.
    func noticed(at screenPoint: CGPoint) {
        if isMoving, screenFrame.contains(screenPoint) { backdrop?.residents?.notice(pt(screenPoint.x - screenFrame.minX, screenPoint.y - screenFrame.minY)) }
    }

    /// The pointer went by while its clicks belong to Finder.
    func passed(at screenPoint: CGPoint) { passed(pt(screenPoint.x - screenFrame.minX, screenPoint.y - screenFrame.minY)) }

    private func passed(_ p: CGPoint) {
        if let pointer, hypot(p.x - pointer.x, p.y - pointer.y) < 200 { backdrop?.brush(from: pointer, to: p) }
        pointer = p
    }

    private func moved(_ event: NSEvent) {
        passed(convert(event.locationInWindow, from: nil))
        if event.type == .mouseMoved { onPointer?() }
    }

    // MARK: Animation

    func play(_ act: Act, _ item: PlantItem) {
        guard isOnScreen(item) else { return }
        let layer: CALayer, duration: TimeInterval
        switch act {
        case .bloom:
            // Its own layer: by now the icon's plant may be gone.
            layer = addLayer(); layer.zPosition = 1
            withoutAnimation { place(layer, item) }
            duration = PlantPainter.bloomDuration
            performances.removeAll { if case .peek = $0.act { return $0.item.id == item.id }; return false }
        case .peek:
            guard let own = layers[item.id], !performances.contains(where: { $0.item.id == item.id }) else { return }
            layer = own
            duration = Squirrel.peekDuration
        }
        performances.append(Performance(act: act, item: item, layer: layer, start: CACurrentMediaTime(), duration: duration))
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 1 / 30, repeats: true) { [weak self] _ in self?.step() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        step()
    }

    private func step() {
        let now = CACurrentMediaTime()
        withoutAnimation {
            performances.removeAll { p in
                let t = (now - p.start) / p.duration
                switch p.act {
                case .bloom(let squirrel):
                    if t >= 1 { p.layer.removeFromSuperlayer(); return true }
                    let calm = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
                    p.layer.contents = picture(p.item, .bloom(t: t, squirrel: squirrel && !calm))
                    return false
                case .peek:
                    // Stop if the plant was changed or cleared meanwhile.
                    guard let current = items.first(where: { $0.id == p.item.id }) else { return true }
                    let over = t >= 1 || current.plant !== p.item.plant
                    p.layer.contents = picture(current, over ? .still : .peek(t: t))
                    return over
                }
            }
        }
        if performances.isEmpty { timer?.invalidate(); timer = nil }
    }

    // MARK: Layers

    private func picture(_ item: PlantItem, _ moment: PlantPainter.Moment = .still) -> CGImage? {
        PlantPainter.image(item.plant, days: item.days, style: item.style, scene: item.scene, scale: item.zoom * pixelsPerPoint, moment: moment)
    }

    private func addLayer() -> CALayer {
        let l = CALayer()
        l.contentsGravity = .resize
        layer?.addSublayer(l)
        return l
    }

    private func artFrame(_ item: PlantItem) -> CGRect {
        let pad = PlantPainter.padding * item.zoom
        return local(item.frame).insetBy(dx: -pad, dy: -pad)
    }

    /// Global top-left coordinates to this view's bottom-left ones.
    private func local(_ frame: CGRect) -> CGRect {
        CGRect(x: frame.minX - screenFrame.minX, y: mainHeight - frame.maxY - screenFrame.minY, width: frame.width, height: frame.height)
    }

    private func place(_ layer: CALayer, _ item: PlantItem) { layer.frame = artFrame(item) }

    private func isOnScreen(_ item: PlantItem) -> Bool { artFrame(item).intersects(bounds) }

    private func withoutAnimation(_ body: () -> Void) {
        CATransaction.begin(); CATransaction.setDisableActions(true); body(); CATransaction.commit()
    }
}
