import AppKit
import QuickLookThumbnailing

/// The outline of an icon inside its 64-point square, so dust and moss can cling
/// to what's really there.
final class IconShape {
    let mask: CGImage
    /// Topmost solid point for each column, or nil where the icon is empty.
    let top: [Double?]
    let left: Double
    let right: Double
    /// The lowest solid point; many icons leave room underneath.
    let bottom: Double

    init?(_ image: CGImage) {
        guard let brush = Brush(size: 64, scale: 2) else { return nil }
        // Fit into the square, centred, like Finder does.
        let fit = 64 / Double(max(image.width, image.height))
        let w = Double(image.width) * fit, h = Double(image.height) * fit
        brush.isolated {
            brush.ctx.translateBy(x: 0, y: 64); brush.ctx.scaleBy(x: 1, y: -1)
            brush.ctx.draw(image, in: CGRect(x: (64 - w) / 2, y: (64 - h) / 2, width: w, height: h))
        }
        guard let mask = brush.image, let data = brush.ctx.data else { return nil }
        let bytes = data.assumingMemoryBound(to: UInt8.self)
        func solid(_ x: Int, _ y: Int) -> Bool { bytes[(y * 128 + x) * 4 + 3] > 150 }
        let top: [Double?] = (0..<64).map { x -> Double? in
            let first = (0..<128).first { solid(x * 2, $0) }
            return first.map { Double($0) / 2 }
        }
        guard let l = top.firstIndex(where: { $0 != nil }), let r = top.lastIndex(where: { $0 != nil }), r - l > 8 else { return nil }
        let lowest: Int = (0..<128).last(where: { y in (l * 2...r * 2).contains(where: { solid($0, y) }) }) ?? 127
        bottom = Double(lowest + 1) / 2
        self.mask = mask; self.top = top; left = Double(l); right = Double(r)
    }

    func edge(_ x: Double) -> Double { top[Int(clamp(x, left, right).rounded())] ?? 8 }

    /// A pile of papers, about the shape of a collapsed Stack.
    static let stack: IconShape = {
        let b = Brush(size: 64, scale: 2)!
        b.fill(CGPath(roundedRect: CGRect(x: 11, y: 5, width: 42, height: 54), cornerWidth: 3, cornerHeight: 3, transform: nil), .rgb(255, 255, 255))
        return IconShape(b.image!)!
    }()
}

/// Loads icon shapes in the background and keeps them until the file changes.
final class IconShapeStore {
    private var shapes: [String: (version: Date, shape: IconShape)] = [:]
    private var loading: Set<String> = []
    private let onLoad: () -> Void

    init(onLoad: @escaping () -> Void) { self.onLoad = onLoad }

    /// nil while the shape is still loading; `onLoad` runs when it's ready.
    func shape(for url: URL, version: Date) -> IconShape? {
        let name = url.lastPathComponent
        let known = shapes[name]
        if known?.version != version && !loading.contains(name) {
            // Quick Look ignores custom icons, which Finder shows over any preview.
            if Self.hasCustomIcon(url), let shape = Self.workspaceIcon(url).flatMap(IconShape.init) {
                shapes[name] = (version, shape)
                return shape
            }
            loading.insert(name)
            // Icon mode is what Finder shows: a preview if there is one, else the icon.
            let request = QLThumbnailGenerator.Request(
                fileAt: url, size: CGSize(width: 64, height: 64), scale: 2, representationTypes: .all)
            request.iconMode = true
            QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { [weak self] thumbnail, _ in
                DispatchQueue.main.async {
                    guard let self else { return }
                    let image = thumbnail?.cgImage ?? Self.workspaceIcon(url)
                    self.shapes[name] = (version, image.flatMap(IconShape.init) ?? .stack)
                    self.loading.remove(name)
                    self.onLoad()
                }
            }
        }
        return known?.shape
    }

    func keepOnly(_ names: Set<String>) { shapes = shapes.filter { names.contains($0.key) } }

    static func hasCustomIcon(_ url: URL) -> Bool {
        var info = [UInt8](repeating: 0, count: 32)
        // Finder flags are bytes 8 and 9; 0x0400 is kHasCustomIcon.
        return getxattr(url.path, "com.apple.FinderInfo", &info, 32, 0, 0) >= 10 && info[8] & 0x04 != 0
    }

    private static func workspaceIcon(_ url: URL) -> CGImage? {
        var rect = CGRect(x: 0, y: 0, width: 128, height: 128)
        return NSWorkspace.shared.icon(forFile: url.path).cgImage(forProposedRect: &rect, context: nil, hints: nil)
    }
}
