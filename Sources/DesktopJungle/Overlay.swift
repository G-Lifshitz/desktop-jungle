import AppKit

/// One thing to draw. Frame is global, top-left origin (same as IconPlacement).
struct OverlayItem: Equatable {
    var frame: CGRect
    var anchor: CGPoint?
    /// nil means a Stack whose files we couldn't work out.
    var stage: Stage?
    var blooming = false
}

/// A transparent, click-through window that sits just above the desktop icons
/// and below every normal window. One per display.
final class OverlayWindow: NSWindow {
    let overlayView = OverlayView()

    init(screen: NSScreen) {
        super.init(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        setFrame(screen.frame, display: false)
        overlayView.screenFrame = screen.frame
        contentView = overlayView
    }
}

final class OverlayView: NSView {
    var screenFrame: CGRect = .zero
    var showAnchors = true

    var items: [OverlayItem] = [] {
        didSet { if items != oldValue { needsDisplay = true } }
    }

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        // Global top-left coords → this view's flipped local coords.
        let mainHeight = NSScreen.screens.first?.frame.height ?? screenFrame.height
        let screenTop = mainHeight - screenFrame.maxY
        func local(_ r: CGRect) -> CGRect {
            r.offsetBy(dx: -screenFrame.minX, dy: -screenTop)
        }

        for item in items {
            let r = local(item.frame)
            guard r.intersects(bounds) else { continue }

            if item.blooming {
                fill(r, color: NSColor.systemPink.withAlphaComponent(0.7), border: .systemPink)
                draw(text: "bloom!", in: r)
            } else if let stage = item.stage {
                if let color = Self.color(for: stage) {
                    fill(r, color: color.withAlphaComponent(0.55), border: color)
                    draw(text: stage.label, in: r)
                } else {
                    // Fresh: thin outline only, so alignment is visible for every icon.
                    outline(r, color: NSColor.white.withAlphaComponent(0.6), dashed: false)
                }
            } else {
                outline(r, color: NSColor.systemRed.withAlphaComponent(0.8), dashed: true)
                draw(text: "?", in: r)
            }

            if showAnchors, let a = item.anchor {
                let p = CGPoint(x: a.x - screenFrame.minX, y: a.y - screenTop)
                let cross = NSBezierPath()
                cross.move(to: CGPoint(x: p.x - 6, y: p.y)); cross.line(to: CGPoint(x: p.x + 6, y: p.y))
                cross.move(to: CGPoint(x: p.x, y: p.y - 6)); cross.line(to: CGPoint(x: p.x, y: p.y + 6))
                cross.lineWidth = 1.5
                NSColor.systemYellow.setStroke()
                cross.stroke()
            }
        }
    }

    static func color(for stage: Stage) -> NSColor? {
        switch stage {
        case .fresh: return nil
        case .dust: return NSColor(calibratedRed: 0.62, green: 0.56, blue: 0.45, alpha: 1)
        case .moss: return NSColor(calibratedRed: 0.42, green: 0.68, blue: 0.28, alpha: 1)
        case .jungle: return NSColor(calibratedRed: 0.06, green: 0.42, blue: 0.14, alpha: 1)
        }
    }

    private func fill(_ r: CGRect, color: NSColor, border: NSColor) {
        let path = NSBezierPath(roundedRect: r, xRadius: 6, yRadius: 6)
        color.setFill(); path.fill()
        border.setStroke(); path.lineWidth = 1.5; path.stroke()
    }

    private func outline(_ r: CGRect, color: NSColor, dashed: Bool) {
        let path = NSBezierPath(roundedRect: r.insetBy(dx: 1, dy: 1), xRadius: 6, yRadius: 6)
        if dashed { path.setLineDash([4, 3], count: 2, phase: 0) }
        path.lineWidth = 1.5
        color.setStroke(); path.stroke()
    }

    private func draw(text: String, in r: CGRect) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 10, weight: .semibold),
            .foregroundColor: NSColor.white,
        ]
        let s = NSAttributedString(string: text, attributes: attrs)
        let size = s.size()
        s.draw(at: CGPoint(x: r.midX - size.width / 2, y: r.minY + 3))
    }
}
