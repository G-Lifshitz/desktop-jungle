import AppKit

/// The growth on one icon. Frame is global, top-left origin.
struct PlantItem: Equatable {
    let id: String
    let frame: CGRect
    let days: Int
    let style: ArtStyle
    let plant: Plant

    static func == (a: PlantItem, b: PlantItem) -> Bool {
        a.id == b.id && a.frame == b.frame && a.days == b.days && a.style == b.style && a.plant === b.plant
    }

    /// Icon points per art point; art is drawn for a 64-point icon.
    var zoom: Double { frame.width / 64 }
}

/// A transparent, click-through window that sits just above the desktop icons
/// and below every normal window. One per display.
final class OverlayWindow: NSWindow {
    let overlayView: OverlayView

    init(screen: NSScreen) {
        overlayView = OverlayView(screen: screen)
        super.init(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        setFrame(screen.frame, display: false)
        contentView = overlayView
    }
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

    init(screen: NSScreen) {
        screenFrame = screen.frame
        mainHeight = NSScreen.screens.first?.frame.height ?? screen.frame.height
        pixelsPerPoint = screen.backingScaleFactor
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
                let sameArt = was.map { $0.plant === item.plant && $0.days == item.days && $0.style == item.style && $0.zoom == item.zoom } ?? false
                if !sameArt || layer.contents == nil { layer.contents = isOnScreen(item) ? picture(item) : nil }
            }
        }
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
        PlantPainter.image(item.plant, days: item.days, style: item.style, scale: item.zoom * pixelsPerPoint, moment: moment)
    }

    private func addLayer() -> CALayer {
        let l = CALayer()
        l.contentsGravity = .resize
        layer?.addSublayer(l)
        return l
    }

    private func artFrame(_ item: PlantItem) -> CGRect {
        let pad = PlantPainter.padding * item.zoom
        // Global top-left coordinates to this view's bottom-left ones.
        return CGRect(x: item.frame.minX - screenFrame.minX,
                      y: mainHeight - item.frame.maxY - screenFrame.minY,
                      width: item.frame.width, height: item.frame.height).insetBy(dx: -pad, dy: -pad)
    }

    private func place(_ layer: CALayer, _ item: PlantItem) { layer.frame = artFrame(item) }

    private func isOnScreen(_ item: PlantItem) -> Bool { artFrame(item).intersects(bounds) }

    private func withoutAnimation(_ body: () -> Void) {
        CATransaction.begin(); CATransaction.setDisableActions(true); body(); CATransaction.commit()
    }
}
