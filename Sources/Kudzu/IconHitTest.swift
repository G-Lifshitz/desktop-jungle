import AppKit

/// Finds which desktop icon a click landed on. Points and frames are global,
/// top-left origin.
enum IconHitTest {
    static func file(at point: CGPoint, placements: [IconPlacement]) -> String? {
        placements
            .filter { $0.kind == .file && clickArea($0.frame).contains(point) }
            .min { distance($0.frame, point) < distance($1.frame, point) }?
            .name
    }

    /// Whether a click at this Cocoa screen point reaches Finder's desktop rather
    /// than a window above it. Click-through overlays like ours don't count.
    static func reachesDesktop(_ screenPoint: NSPoint) -> Bool { layer(at: screenPoint) == Int(CGWindowLevelForKey(.desktopIconWindow)) }

    /// The same, but the ground counts too.
    static func isDesktop(_ screenPoint: NSPoint) -> Bool { layer(at: screenPoint).map { $0 <= Int(CGWindowLevelForKey(.desktopIconWindow)) + 1 } ?? false }

    private static func layer(at screenPoint: NSPoint) -> Int? {
        let number = NSWindow.windowNumber(at: screenPoint, belowWindowWithWindowNumber: 0)
        guard number > 0,
              let list = CGWindowListCopyWindowInfo(.optionIncludingWindow, CGWindowID(number)) as? [[String: Any]],
              let layer = list.first?[kCGWindowLayer as String] as? Int else { return nil }
        return layer
    }

    /// The icon plus its two-line label, which opens the file too.
    private static func clickArea(_ icon: CGRect) -> CGRect {
        CGRect(x: icon.minX - 20, y: icon.minY, width: icon.width + 40, height: icon.height + 38)
    }

    private static func distance(_ r: CGRect, _ p: CGPoint) -> CGFloat {
        hypot(r.midX - p.x, r.midY - p.y)
    }
}
