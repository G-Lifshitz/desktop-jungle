import AppKit
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import Kudzu

/// Makes the pictures in the README from the app's own art, on a made-up desktop,
/// so no real one ends up in them: KUDZU_README=assets swift test --filter ReadmePictures
final class ReadmePictures: XCTestCase {
    private func folder() throws -> URL {
        guard let path = ProcessInfo.processInfo.environment["KUDZU_README"] else { throw XCTSkip("no KUDZU_README") }
        return URL(fileURLWithPath: path)
    }

    private func blueFolder() throws -> (CGImage, IconShape) {
        let b = try XCTUnwrap(Brush(size: 64, scale: 2)); BackdropPainter.folder(b)
        let icon = try XCTUnwrap(b.image)
        return (icon, try XCTUnwrap(IconShape(icon)))
    }

    private static func text(_ b: Brush, _ s: String, x: Double, y: Double, size: Double, weight: NSFont.Weight = .medium) {
        let shade = NSShadow(); shade.shadowColor = NSColor.black.withAlphaComponent(0.55); shade.shadowBlurRadius = 2; shade.shadowOffset = NSSize(width: 0, height: -1)
        let t = NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: NSColor.white, .shadow: shade])
        NSGraphicsContext.saveGraphicsState(); defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: b.ctx, flipped: true)
        t.draw(at: NSPoint(x: x - t.size().width / 2, y: y))
    }

    // MARK: The clip

    /// One desktop in one scenery, that can be drawn at any age.
    private final class Desktop {
        static let w = 720.0, h = 440.0
        static let names = ["Old drafts", "Taxes 2019", "Misc", "To sort"]
        static let window = CGRect(x: 372, y: 92, width: 300, height: 150)
        let scene: Scene, stage: Backdrop, icon: CGImage, shape: IconShape
        let spots = names.indices.map { CGRect(x: 48 + Double($0 % 2) * 132, y: 66 + Double($0 / 2) * 136, width: 72, height: 72) }
        private var plants: [String: CGImage] = [:], strips: [Int: CGImage] = [:], runners: [PerchPainter.Pose: CGImage] = [:]
        private var under: CGImage?, over: CGImage?

        init(_ scene: Scene, _ icon: CGImage, _ shape: IconShape) {
            self.scene = scene; self.icon = icon; self.shape = shape
            stage = Backdrop(scene, .botanical, size: CGSize(width: Self.w, height: Self.h), floor: 0, pixelsPerPoint: 1)
            stage.show(spots.enumerated().map { BackdropIcon(id: "\($0)", frame: $1, shape: shape) }) { CGRect(x: $0.minX, y: Self.h - $0.maxY, width: $0.width, height: $0.height) }
            under = still(stage.back); over = still(stage.front)
        }

        private func still(_ layer: CALayer) -> CGImage? {
            guard let b = Brush(width: Self.w, height: Self.h, scale: 1) else { return nil }
            func paint(_ l: CALayer, _ x: Double, _ y: Double) {
                guard !l.isHidden else { return }
                let x = x + l.frame.minX, y = y + l.frame.minY
                if let c = l.contents { b.draw(c as! CGImage, x: x, y: Self.h - y - l.frame.height, width: l.frame.width, height: l.frame.height) }
                l.sublayers?.sorted { $0.zPosition < $1.zPosition }.forEach { paint($0, x, y) }
            }
            paint(layer, 0, 0)
            return b.image
        }

        private func plant(_ i: Int, _ days: Int, _ moment: PlantPainter.Moment) -> CGImage? {
            let key = "\(i) \(days) \(moment)"
            if plants[key] == nil { plants[key] = PlantPainter.image(Plant(seed: UInt32(40 + i), shape: shape), days: days, style: .botanical, scene: scene, scale: 72 / 64, moment: moment) }
            return plants[key]
        }

        /// `run` is how far along the window the animal is, `t` the seconds, for what falls.
        func draw(_ b: Brush, days: [Int], moments: [Int: PlantPainter.Moment], run: Double?, t: Double, caption: String) {
            let w = Self.w, h = Self.h, win = Self.window
            b.fill(CGPath(rect: CGRect(x: 0, y: 0, width: w, height: h), transform: nil), scene == .ocean ? .hex(0x2F86B4) : .hex(0x6E86A6))
            if let under { b.draw(under, x: 0, y: 0, width: w, height: h) }
            for (i, f) in spots.enumerated() {
                b.draw(icon, x: f.minX, y: f.minY, size: f.width)
                let z = f.width / 64
                if let art = plant(i, days[i], moments[i] ?? .still) { b.draw(art, x: f.minX - PlantPainter.padding * z, y: f.minY - PlantPainter.padding * z, size: PlantPainter.box * z) }
                ReadmePictures.text(b, Self.names[i], x: f.midX, y: f.maxY + 6, size: 12)
            }
            if let over { b.draw(over, x: 0, y: 0, width: w, height: h) }
            for (n, d) in BackdropPainter.drifts(scene, .botanical).enumerated() {
                guard let p = d.picture else { continue }
                var r = SeededRandom(UInt32(5 + n))
                for _ in 0..<max(2, Int(d.rate * w / 1500 * h / d.speed)) {
                    let x = r.next(0, w), y = (r.next(0, h) + d.speed * t).truncatingRemainder(dividingBy: h)
                    b.isolated { b.ctx.setAlpha(d.alpha); b.draw(p, x: x + sin(t + x) * 8, y: scene == .ocean ? h - y : y, size: d.size) }
                }
            }
            // A window with nothing in it, for things to land on.
            b.fill(CGPath(roundedRect: win, cornerWidth: 10, cornerHeight: 10, transform: nil), .hex(0xF4F5F7))
            b.isolated {
                b.ctx.addPath(CGPath(roundedRect: win, cornerWidth: 10, cornerHeight: 10, transform: nil)); b.ctx.clip()
                b.fill(CGPath(rect: CGRect(x: win.minX, y: win.minY, width: win.width, height: 30), transform: nil), .hex(0xDFE2E7))
                for (i, c) in [0xF0645A, 0xF5BD4F, 0x5FC454].enumerated() { b.circle(win.minX + 18 + Double(i) * 18, win.minY + 15, 5.5, .hex(UInt32(c))) }
                for (i, long) in [210.0, 246, 180, 228].enumerated() { b.fill(CGPath(roundedRect: CGRect(x: win.minX + 22, y: win.minY + 50 + Double(i) * 22, width: long, height: 8), cornerWidth: 4, cornerHeight: 4, transform: nil), .hex(0xD5D9E0)) }
            }
            let level = Int(clamp(Double(days[0]) / 100) * 20)
            if strips[level] == nil { strips[level] = PerchPainter.strip(scene, width: win.width - 12, level: Double(level) / 20, seed: 9, style: .botanical, scale: 2) }
            if let s = strips[level] { b.draw(s, x: win.minX + 6, y: win.minY - PerchPainter.above, width: win.width - 12, height: PerchPainter.above + PerchPainter.below) }
            if let run {
                let g = PerchPainter.gait(scene), strides = run / g.stride, pose = PerchPainter.pose(scene, strides: strides), part = strides - strides.rounded(.down)
                if runners[pose] == nil { runners[pose] = PerchPainter.runner(scene, pose, style: .botanical, scale: 2) }
                let z = 0.8, size = PerchPainter.runnerSize, x = win.maxX - 30 - run, y = win.minY - 3 - sin(part * .pi) * g.hop
                if let a = runners[pose] { b.draw(a, x: x - size.width * z / 2, y: y - size.height * z + 4, width: size.width * z, height: size.height * z) }
            }
            ReadmePictures.text(b, caption, x: win.midX, y: 20, size: 22, weight: .bold)
        }
    }

    func testClip() throws {
        let out = try folder().appendingPathComponent("demo.gif"), (icon, shape) = try blueFolder(), fps = 12.5
        var frames: [CGImage] = []
        func film(_ seconds: Double, _ scene: Desktop, _ body: (Brush, Double) -> Void) throws {
            for i in 0..<Int(seconds * fps) {
                let b = try XCTUnwrap(Brush(width: Desktop.w, height: Desktop.h, scale: 1))
                body(b, Double(i) / fps); frames.append(try XCTUnwrap(b.image))
            }
        }
        let jungle = Desktop(.jungle, icon, shape)
        try film(8.6, jungle) { b, t in
            let day = Int(clamp((t - 0.7) / 3.6) * 130), opened = t > 6.2
            var days = [day, max(0, day - 12), day, max(0, day - 25)], moments: [Int: PlantPainter.Moment] = [:]
            if t > 4.4, t < 6 { moments[0] = .peek(t: (t - 4.4) / 1.6) }
            if t > 6.2, t < 7.8 { moments[3] = .bloom(t: (t - 6.2) / 1.6, squirrel: true) } else if t >= 7.8 { days[3] = 0 }
            jungle.draw(b, days: days, moments: moments, run: t > 4.6 && t < 5.9 ? (t - 4.6) * 185 : nil, t: t, caption: opened ? "Open one: it blooms" : day == 0 ? "A clean desktop" : "Ignored for \(day) days")
        }
        for (scene, name) in [(Scene.forest, "Forest"), (.desert, "Desert"), (.snow, "Winter"), (.ocean, "Ocean"), (.summer, "Summer"), (.spring, "Spring"), (.autumn, "Autumn")] {
            let d = Desktop(scene, icon, shape)
            try film(1.44, d) { b, t in d.draw(b, days: [130, 118, 130, 105], moments: [:], run: 60 + t * PerchPainter.gait(scene).speed * 0.7, t: t, caption: name) }
        }
        try Self.write(frames, to: out, delay: 1 / fps)
    }

    /// Leaves out what didn't change since the frame before, which makes it far smaller.
    private static func write(_ frames: [CGImage], to url: URL, delay: Double) throws {
        let data = NSMutableData(), to = try XCTUnwrap(CGImageDestinationCreateWithData(data, UTType.gif.identifier as CFString, frames.count, nil))
        CGImageDestinationSetProperties(to, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        var shown: [UInt32] = []
        for f in frames {
            let ctx = try XCTUnwrap(CGContext(data: nil, width: f.width, height: f.height, bitsPerComponent: 8, bytesPerRow: f.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            ctx.draw(f, in: CGRect(x: 0, y: 0, width: f.width, height: f.height))
            let p = try XCTUnwrap(ctx.data).bindMemory(to: UInt32.self, capacity: f.width * f.height), now = Array(UnsafeBufferPointer(start: p, count: f.width * f.height))
            if !shown.isEmpty { for i in now.indices where now[i] == shown[i] { p[i] = 0 } }
            shown = now
            CGImageDestinationAddImage(to, try XCTUnwrap(ctx.makeImage()), [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFUnclampedDelayTime: delay, kCGImagePropertyGIFDelayTime: delay]] as CFDictionary)
        }
        XCTAssertTrue(CGImageDestinationFinalize(to))
        try keepingFrames(data as Data).write(to: url)
    }

    /// ImageIO asks for every frame to be wiped before the next. This asks to leave it, so the next only adds.
    private static func keepingFrames(_ gif: Data) throws -> Data {
        var b = [UInt8](gif), i = 13
        func table(_ flags: UInt8) -> Int { flags & 0x80 == 0 ? 0 : 3 << (Int(flags & 7) + 1) }
        func skipBlocks() { while b[i] != 0 { i += Int(b[i]) + 1 }; i += 1 }
        i += table(b[10])
        while b[i] != 0x3B {
            switch b[i] {
            case 0x21:
                if b[i + 1] == 0xF9 { b[i + 3] = b[i + 3] & 0b1110_0011 | 1 << 2 }
                i += 2; skipBlocks()
            case 0x2C: i += 10 + table(b[i + 9]) + 1; skipBlocks()
            default: throw CocoaError(.fileReadCorruptFile)
            }
        }
        return Data(b)
    }

    // MARK: Pictures

    private func save(_ b: Brush, _ name: String) throws {
        try NSBitmapImageRep(cgImage: XCTUnwrap(b.image)).representation(using: .png, properties: [:])!.write(to: folder().appendingPathComponent(name))
    }

    func testStyles() throws {
        _ = try folder()
        let (icon, shape) = try blueFolder()
        let steps: [(Int, PlantPainter.Moment)] = [(14, .still), (46, .still), (120, .peek(t: 0.5)), (120, .bloom(t: 0.5, squirrel: false))]
        for (style, name) in [(ArtStyle.botanical, "botanical"), (.paper, "paper-cut"), (.pixel, "pixel")] {
            let b = try XCTUnwrap(Brush(width: 600, height: 140, scale: 2))
            b.fill(CGPath(roundedRect: CGRect(x: 0, y: 0, width: 600, height: 140), cornerWidth: 14, cornerHeight: 14, transform: nil), .hex(0x7D7596))
            for (i, (days, moment)) in steps.enumerated() {
                let x = Double(i) * 150 + 43, y = 44.0, p = PlantPainter.padding
                b.draw(icon, x: x, y: y, size: 64)
                b.draw(try XCTUnwrap(PlantPainter.image(Plant(seed: 11, shape: shape), days: days, style: style, scale: 2, moment: moment)), x: x - p, y: y - p, size: PlantPainter.box)
            }
            try save(b, "style-\(name).png")
        }
    }

    func testSceneries() throws {
        _ = try folder()
        let w = 280.0, h = 150.0, gap = 12.0, b = try XCTUnwrap(Brush(width: w * 4 + gap * 3, height: h * 2 + gap, scale: 2))
        for (i, (scene, name)) in [(Scene.jungle, "Jungle"), (.forest, "Forest"), (.desert, "Desert"), (.snow, "Winter"), (.ocean, "Ocean"), (.summer, "Summer"), (.spring, "Spring"), (.autumn, "Autumn")].enumerated() {
            let x = Double(i % 4) * (w + gap), y = Double(i / 4) * (h + gap)
            try b.isolated {
                b.ctx.addPath(CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: 12, cornerHeight: 12, transform: nil)); b.ctx.clip()
                b.draw(try XCTUnwrap(BackdropPainter.preview(scene, style: .botanical, width: w, height: h, scale: 2)), x: x, y: y, width: w, height: h)
                Self.text(b, name, x: x + w / 2, y: y + 8, size: 14, weight: .semibold)
            }
        }
        try save(b, "sceneries.png")
    }
}
