import AppKit

/// A stretch of a window's top edge that can be seen. Global, top-left origin.
struct Perch: Hashable {
    let window: CGWindowID
    let left, right, y: Double
    var width: Double { right - left }
}

struct OpenWindow: Equatable {
    let id: CGWindowID
    let frame: CGRect
    /// Ordinary windows can be sat on. Others, like palettes, only cover things.
    let ordinary: Bool
}

enum WindowTops {
    static let shortest = 90.0

    /// Everything on screen from front to back. Needs no permission: only where
    /// windows are, never what's in them or what they're called.
    static func openWindows(largest: CGSize) -> [OpenWindow] {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        return list.compactMap { w in
            guard let id = w[kCGWindowNumber as String] as? CGWindowID, let layer = w[kCGWindowLayer as String] as? Int, (0..<20).contains(layer),
                  (w[kCGWindowAlpha as String] as? Double ?? 1) > 0.5,
                  let bounds = w[kCGWindowBounds as String] as? NSDictionary, let frame = CGRect(dictionaryRepresentation: bounds) else { return nil }
            // The Dock and some utilities lie over the whole screen without being seen.
            if layer > 0, frame.width >= largest.width || frame.height >= largest.height { return nil }
            return OpenWindow(id: id, frame: frame, ordinary: layer == 0)
        }
    }

    /// Where someone running off the end of `p` could land, the nearest first.
    static func leaps(from p: Perch, right: Bool, to all: [Perch]) -> [(perch: Perch, x: Double)] {
        let off = right ? p.right - 26 : p.left + 26
        return all.compactMap { q -> (Perch, Double)? in
            guard q != p, q.width >= 150, (-170...330).contains(q.y - p.y) else { return nil }
            let x = right ? max(q.left + 26, off + 50) : min(q.right - 26, off - 50)
            // Near enough, and with room left to run on.
            guard abs(x - off) <= 300, right ? x <= q.right - 90 : x >= q.left + 90 else { return nil }
            return (q, x)
        }.sorted { abs($0.1 - off) < abs($1.1 - off) }.map { (perch: $0.0, x: $0.1) }
    }

    /// The parts of each top edge that no window in front covers.
    static func perches(_ windows: [OpenWindow]) -> [Perch] {
        var found: [Perch] = []
        for (i, w) in windows.enumerated() where w.ordinary && w.frame.width >= 200 && w.frame.height >= 90 {
            let y = Double(w.frame.minY)
            // Windows have round corners.
            var free = [(Double(w.frame.minX) + 8, Double(w.frame.maxX) - 8)]
            for f in windows[..<i].map(\.frame) where f.minY < y + 5 && f.maxY > y - 16 {
                free = free.flatMap { a, z -> [(Double, Double)] in
                    let l = Double(f.minX) - 3, r = Double(f.maxX) + 3
                    guard l < z, r > a else { return [(a, z)] }
                    return [(a, l), (r, z)].filter { $0.1 > $0.0 }
                }
            }
            found += free.filter { $0.1 - $0.0 >= shortest }.map { Perch(window: w.id, left: $0.0, right: $0.1, y: y) }
        }
        return Array(found.prefix(14))
    }
}
