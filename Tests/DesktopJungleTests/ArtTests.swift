import AppKit
import UniformTypeIdentifiers
import XCTest
@testable import DesktopJungle

final class ArtTests: XCTestCase {
    private func bytes(_ image: CGImage?) -> Data? { image?.dataProvider?.data as Data? }
    private func isEmpty(_ image: CGImage?) -> Bool { bytes(image).map { $0.allSatisfy { $0 == 0 } } ?? false }

    func testGrowthStartsWithTheStages() {
        XCTAssertEqual(Growth(days: 6).dust, 0)
        XCTAssertGreaterThan(Growth(days: 7).dust, 0)
        XCTAssertEqual(Growth(days: 29).moss, 0)
        XCTAssertGreaterThan(Growth(days: 30).moss, 0)
        XCTAssertEqual(Growth(days: 89).wild, 0)
        XCTAssertTrue(Growth(days: 90).hidesSquirrel)
    }

    func testEveryStyleDrawsTheSamePlantEveryTime() {
        for style in ArtStyle.allCases {
            let a = PlantPainter.image(Plant(seed: 5, shape: .stack), days: 120, style: style, scale: 2)
            let b = PlantPainter.image(Plant(seed: 5, shape: .stack), days: 120, style: style, scale: 2)
            let other = PlantPainter.image(Plant(seed: 6, shape: .stack), days: 120, style: style, scale: 2)
            XCTAssertFalse(isEmpty(a))
            XCTAssertEqual(bytes(a), bytes(b))
            XCTAssertNotEqual(bytes(a), bytes(other))
        }
    }

    func testFreshFilesAndFinishedBloomsAreClean() {
        let plant = Plant(seed: 5, shape: .stack)
        for style in ArtStyle.allCases {
            XCTAssertTrue(isEmpty(PlantPainter.image(plant, days: 0, style: style, scale: 2)))
            XCTAssertTrue(isEmpty(PlantPainter.image(plant, days: 120, style: style, scale: 2, moment: .bloom(t: 1, squirrel: true))))
        }
    }

    func testSquirrelStartsAndEndsHidden() {
        let plant = Plant(seed: 5, shape: .stack)
        for style in ArtStyle.allCases {
            let still = bytes(PlantPainter.image(plant, days: 120, style: style, scale: 2))
            func frame(_ t: Double) -> Data? { bytes(PlantPainter.image(plant, days: 120, style: style, scale: 2, moment: .peek(t: t))) }
            XCTAssertEqual(frame(0), still)
            XCTAssertNotEqual(frame(0.5), still)
            XCTAssertEqual(frame(1), still)
        }
    }

    // MARK: Overlay

    private func item(_ x: Double, _ y: Double, _ days: Int, _ plant: Plant, _ style: ArtStyle = .paper) -> PlantItem {
        PlantItem(id: "file/a", frame: CGRect(x: x, y: y, width: 64, height: 64), days: days, style: style, plant: plant)
    }

    func testOverlayLayersFollowIconsAndCleanUpAfterAnimating() throws {
        let screen = try XCTUnwrap(NSScreen.screens.first)
        let view = OverlayView(screen: screen)
        let plant = Plant(seed: 5, shape: .stack), pad = PlantPainter.padding
        func layers() -> [CALayer] { view.layer?.sublayers ?? [] }

        view.items = [item(100, 200, 120, plant)]
        XCTAssertEqual(layers().first?.frame.minX, 100 - pad)
        XCTAssertEqual(layers().first?.frame.maxY, screen.frame.height - 200 + pad)
        let art = layers().first?.contents as AnyObject?

        view.items = [item(300, 200, 120, plant)]
        XCTAssertEqual(layers().count, 1)
        XCTAssertEqual(layers().first?.frame.minX, 300 - pad)
        XCTAssertTrue(layers().first?.contents as AnyObject? === art, "moving shouldn't redraw")

        // A squirrel visit changes the picture, then puts it back.
        let still = bytes((layers().first?.contents).map { $0 as! CGImage })
        view.play(.peek, item(300, 200, 120, plant))
        RunLoop.main.run(until: Date().addingTimeInterval(2))
        XCTAssertNotEqual(bytes((layers().first?.contents).map { $0 as! CGImage }), still)
        RunLoop.main.run(until: Date().addingTimeInterval(Squirrel.peekDuration - 1.7))
        XCTAssertEqual(bytes((layers().first?.contents).map { $0 as! CGImage }), still)

        // The file is dealt with: its plant goes, the bloom plays, nothing is left.
        view.items = []
        XCTAssertTrue(layers().isEmpty)
        view.play(.bloom(squirrel: true), item(300, 200, 120, plant))
        XCTAssertEqual(layers().count, 1)
        RunLoop.main.run(until: Date().addingTimeInterval(PlantPainter.bloomDuration + 0.3))
        XCTAssertTrue(layers().isEmpty)
    }

    // MARK: Scenery

    func testSeasonalFollowsTheCalendar() throws {
        let calendar = Calendar(identifier: .gregorian)
        func scene(_ month: Int, south: Bool) throws -> Scene {
            Scenery.seasonal.scene(on: try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: month, day: 15))), south: south)
        }
        XCTAssertEqual(try (1...12).map { try scene($0, south: false) },
                       [.snow, .snow, .spring, .spring, .spring, .ocean, .ocean, .ocean, .autumn, .autumn, .autumn, .snow])
        XCTAssertEqual(try scene(12, south: true), .ocean)
        XCTAssertEqual(try scene(7, south: true), .snow)
    }

    func testChoicesAreRemembered() throws {
        let name = "app.desktopjungle.tests", store = try XCTUnwrap(UserDefaults(suiteName: name))
        store.removePersistentDomain(forName: name)
        defer { store.removePersistentDomain(forName: name) }
        let first = Settings(store: store)
        XCTAssertEqual(first.scenery, .jungle)
        var changes = 0
        first.onChange = { changes += 1 }
        first.scenery = .ocean; first.style = .pixel; first.visitors = false
        XCTAssertEqual(changes, 3)
        let second = Settings(store: store)
        XCTAssertEqual(second.scenery, .ocean); XCTAssertEqual(second.style, .pixel); XCTAssertFalse(second.visitors)
    }

    func testSceneryComesAndGoesWithoutTouchingPlants() throws {
        let screen = try XCTUnwrap(NSScreen.screens.first), view = OverlayView(screen: screen)
        view.items = [item(100, 200, 120, Plant(seed: 5, shape: .stack))]
        let icon = BackdropIcon(id: "file/a", frame: CGRect(x: 100, y: 200, width: 64, height: 64), shape: .stack)
        for scene in Scene.allCases {
            view.setBackdrop([icon], scene: scene, style: .botanical)
            XCTAssertEqual(view.layer?.sublayers?.count, 3, "\(scene)")
        }
        view.setBackdrop(nil, scene: .snow, style: .botanical)
        XCTAssertEqual(view.layer?.sublayers?.count, 1)
    }

    func testNothingMovesWhileTheDesktopIsHidden() throws {
        try XCTSkipIf(ProcessInfo.processInfo.isLowPowerModeEnabled || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        let view = OverlayView(screen: try XCTUnwrap(NSScreen.screens.first))
        for scene in Scene.allCases {
            view.setBackdrop([], scene: scene, style: .botanical)
            XCTAssertFalse(view.isMoving, "\(scene): not on screen yet")
            view.updateMotion(visible: true)
            XCTAssertTrue(view.isMoving, "\(scene)")
            view.updateMotion(visible: false)
            XCTAssertFalse(view.isMoving, "\(scene)")
        }
    }

    func testWhateverLandsOnAnIconLeavesItReadable() throws {
        for style in ArtStyle.allCases {
            for scene in Scene.allCases where BackdropPainter.hasTopping(scene) {
                let image = try XCTUnwrap(BackdropPainter.topping(scene, .stack, seed: 3, style: style, scale: 2))
                XCTAssertFalse(isEmpty(image))
                let data = try XCTUnwrap(bytes(image)), p = SnowPainter.padding
                XCTAssertEqual(data[Int((40 + p) * 2) * image.bytesPerRow + Int((32 + p) * 2) * 4 + 3], 0, "\(scene) \(style)")
            }
        }
    }

    func testEverySceneryClearsUpAfterABloom() {
        let plant = Plant(seed: 5, shape: .stack)
        for style in ArtStyle.allCases {
            for scene in Scene.allCases {
                func picture(_ days: Int, _ m: PlantPainter.Moment) -> CGImage? { PlantPainter.image(plant, days: days, style: style, scene: scene, scale: 2, moment: m) }
                XCTAssertTrue(isEmpty(picture(120, .bloom(t: 1, squirrel: true))), "\(scene) \(style)")
                XCTAssertEqual(isEmpty(picture(0, .still)), !scene.dressesFreshFiles, "\(scene) \(style)")
                if scene != .jungle {
                    for days in [14, 46, 120] {
                        XCTAssertNotEqual(bytes(picture(days, .still)), bytes(PlantPainter.image(plant, days: days, style: style, scale: 2)), "\(scene) \(style) \(days): must not look like the jungle")
                    }
                }
                XCTAssertNotEqual(bytes(picture(120, .peek(t: 0.5))), bytes(picture(120, .still)), "\(scene) \(style)")
            }
        }
    }

    /// Set JUNGLE_SCENERY to a folder to get a picture of every scenery in every style.
    func testSceneryPictures() throws {
        guard let folder = ProcessInfo.processInfo.environment["JUNGLE_SCENERY"] else { throw XCTSkip("no JUNGLE_SCENERY") }
        let w = 1000.0, h = 360.0, k = 1.5
        let small = try XCTUnwrap(Brush(size: 64, scale: 2)); BackdropPainter.folder(small)
        let icon = try XCTUnwrap(small.image), shape = try XCTUnwrap(IconShape(icon))
        for scene in Scene.allCases {
            let out = try XCTUnwrap(Brush(width: w, height: h * 3, scale: k))
            out.fill(CGPath(rect: CGRect(x: 0, y: 0, width: w, height: h * 3), transform: nil), .hex(scene == .ocean ? 0x2F86B4 : 0x6E86A6))
            for (row, style) in ArtStyle.allCases.enumerated() {
                let stage = Backdrop(scene, style, size: CGSize(width: w, height: h), floor: 20, pixelsPerPoint: k), top = Double(row) * h
                func paint(_ l: CALayer) {
                    if let c = l.contents, !l.isHidden { out.draw(c as! CGImage, x: l.frame.minX, y: top + h - l.frame.maxY, width: l.frame.width, height: l.frame.height) }
                    l.sublayers?.forEach(paint)
                }
                let moments: [(Int, PlantPainter.Moment)] = [(0, .still), (14, .still), (46, .still), (130, .still), (130, .peek(t: 0.45)), (130, .bloom(t: 0.45, squirrel: true))]
                let frames = moments.indices.map { CGRect(x: 60 + Double($0) * 155, y: 90, width: 84, height: 84) }
                stage.show(frames.enumerated().map { BackdropIcon(id: "\($0)", frame: $1, shape: shape) }) { CGRect(x: $0.minX, y: h - $0.maxY, width: $0.width, height: $0.height) }
                for f in frames { out.draw(icon, x: f.minX, y: top + f.minY, size: 84) }
                paint(stage.back)
                for (i, (days, moment)) in moments.enumerated() {
                    let z = 84 / 64.0, art = try XCTUnwrap(PlantPainter.image(Plant(seed: UInt32(40 + i), shape: shape), days: days, style: style, scene: scene, scale: z * k, moment: moment))
                    out.draw(art, x: frames[i].minX - 48 * z, y: top + frames[i].minY - 48 * z, size: PlantPainter.box * z)
                }
                paint(stage.front)
                if scene == .ocean { for (i, f) in OceanPainter.Fish.allCases.enumerated() { out.draw(BackdropPainter.fish(f, style, scale: 1.5 * k)!, x: 330 + Double(i) * 90, y: top + 240, width: 60, height: 48) } }
                if scene == .desert { out.draw(BackdropPainter.tumbleweed(style, scale: 1.6 * k)!, x: 430, y: top + 262, width: 51, height: 51) }
            }
            try NSBitmapImageRep(cgImage: XCTUnwrap(out.image)).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: folder + "/\(scene).png"))
        }
    }

    /// Set JUNGLE_SETTINGS to a path to get a picture of the settings window.
    func testSettingsPicture() throws {
        guard let path = ProcessInfo.processInfo.environment["JUNGLE_SETTINGS"] else { throw XCTSkip("no JUNGLE_SETTINGS") }
        let name = "app.desktopjungle.tests.picture", store = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { store.removePersistentDomain(forName: name) }
        let window = SettingsWindow(settings: Settings(store: store))
        window.appearance = NSAppearance(named: .darkAqua)
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        let view = try XCTUnwrap(window.contentView), rep = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.effectiveAppearance.performAsCurrentDrawingAppearance {
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
            NSColor.windowBackgroundColor.setFill(); view.bounds.fill()
        }
        view.cacheDisplay(in: view.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    }

    /// Set JUNGLE_SHEET to a path to get a picture of all the art, for looking at.
    func testContactSheet() throws {
        guard let path = ProcessInfo.processInfo.environment["JUNGLE_SHEET"] else { throw XCTSkip("no JUNGLE_SHEET") }
        let moments: [(Int, PlantPainter.Moment)] = [
            (14, .still), (46, .still), (120, .still), (120, .peek(t: 0.12)), (120, .peek(t: 0.5)),
            (120, .bloom(t: 0.25, squirrel: true)), (120, .bloom(t: 0.5, squirrel: false)),
        ]
        let icons = [NSWorkspace.shared.icon(for: .folder), NSWorkspace.shared.icon(for: .plainText)]
        let cell = 150.0, k = 2.0, columns = moments.count
        let ctx = CGContext(data: nil, width: Int(cell * k) * columns, height: Int(cell * k) * 6, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.scaleBy(x: k, y: k)
        ctx.setFillColor(.hex(0x7D7596)); ctx.fill(CGRect(x: 0, y: 0, width: 2000, height: 2000))
        for (s, style) in ArtStyle.allCases.enumerated() {
            for (n, icon) in icons.enumerated() {
                var rect = CGRect(x: 0, y: 0, width: 128, height: 128)
                let image = icon.cgImage(forProposedRect: &rect, context: nil, hints: nil)!
                let plant = Plant(seed: UInt32(11 + n * 4 + s), shape: IconShape(image)!)
                for (c, (days, moment)) in moments.enumerated() {
                    let x = Double(c) * cell + 43, y = Double(5 - s * 2 - n) * cell + 43
                    ctx.draw(image, in: CGRect(x: x, y: y, width: 64, height: 64))
                    let p = PlantPainter.padding, art = PlantPainter.image(plant, days: days, style: style, scale: k, moment: moment)!
                    ctx.draw(art, in: CGRect(x: x - p, y: y - p, width: PlantPainter.box, height: PlantPainter.box))
                }
            }
        }
        try NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    }

    /// Set JUNGLE_ICON to a path to draw the app icon (see scripts/make-icon.sh).
    func testAppIcon() throws {
        guard let path = ProcessInfo.processInfo.environment["JUNGLE_ICON"] else { throw XCTSkip("no JUNGLE_ICON") }
        let small = try XCTUnwrap(Brush(size: 64, scale: 2)); BackdropPainter.folder(small)
        let plant = Plant(seed: 44, shape: try XCTUnwrap(IconShape(try XCTUnwrap(small.image))))

        // Apple's grid: an 824 tile centred on 1024.
        let icon = try XCTUnwrap(Brush(size: 1024, scale: 1)), zoom = 7.6
        let tile = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 185, cornerHeight: 185, transform: nil)
        icon.shadow(true, blur: 24, drop: 10, alpha: 0.35); icon.fill(tile, .hex(0x1F6B4A)); icon.shadow(false)
        icon.fill(tile, [(0, .hex(0xBFEBC4)), (1, .hex(0x2F9C6B))], from: pt(0, 100), to: pt(0, 924))
        let x = 512 - 32 * zoom, y = 330.0
        icon.isolated { icon.ctx.translateBy(x: x, y: y); icon.ctx.scaleBy(x: zoom, y: zoom); BackdropPainter.folder(icon) }
        let art = try XCTUnwrap(PlantPainter.image(plant, days: 150, style: .paper, scale: zoom, moment: .peek(t: 0.3)))
        icon.draw(art, x: x - PlantPainter.padding * zoom, y: y - PlantPainter.padding * zoom, size: PlantPainter.box * zoom)
        try NSBitmapImageRep(cgImage: XCTUnwrap(icon.image)).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    }

    /// Set JUNGLE_SOCIAL to a path to draw the picture shown when the repo is
    /// shared (see scripts/make-icon.sh). GitHub wants 1280 x 640.
    func testSocialPreview() throws {
        guard let path = ProcessInfo.processInfo.environment["JUNGLE_SOCIAL"] else { throw XCTSkip("no JUNGLE_SOCIAL") }
        let small = try XCTUnwrap(Brush(size: 64, scale: 2)); BackdropPainter.folder(small)
        let shape = try XCTUnwrap(IconShape(try XCTUnwrap(small.image)))
        let b = try XCTUnwrap(Brush(size: 1280, scale: 1))
        b.fill(CGPath(rect: CGRect(x: 0, y: 0, width: 1280, height: 640), transform: nil),
               [(0, .hex(0x2B8A60)), (1, .hex(0x123F30))], from: pt(0, 0), to: pt(0, 640))

        func file(_ days: Int, _ x: Double, _ y: Double, _ zoom: Double, seed: UInt32, _ moment: PlantPainter.Moment = .still) throws {
            b.isolated {
                b.ctx.translateBy(x: x, y: y); b.ctx.scaleBy(x: zoom, y: zoom)
                BackdropPainter.folder(b)
            }
            let art = try XCTUnwrap(PlantPainter.image(Plant(seed: seed, shape: shape), days: days, style: .botanical, scale: zoom, moment: moment))
            b.draw(art, x: x - PlantPainter.padding * zoom, y: y - PlantPainter.padding * zoom, size: PlantPainter.box * zoom)
        }
        try file(150, 780, 172, 5.5, seed: 44, .peek(t: 0.3))

        func text(_ s: String, _ size: Double, _ weight: NSFont.Weight, _ color: CGColor, x: Double, baseline: Double) {
            let base = NSFont.systemFont(ofSize: size, weight: weight)
            let font = base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? base
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [
                .font: font, NSAttributedString.Key(kCTForegroundColorAttributeName as String): color]))
            b.isolated {
                b.ctx.translateBy(x: x, y: baseline); b.ctx.scaleBy(x: 1, y: -1)
                b.ctx.textPosition = .zero
                CTLineDraw(line, b.ctx)
            }
        }
        text("Desktop", 124, .heavy, .hex(0xFFFFFF), x: 80, baseline: 262)
        text("Jungle", 124, .heavy, .hex(0xFFFFFF), x: 80, baseline: 384)
        text("The files you ignore get overgrown.", 34, .medium, .hex(0xD5F2DC), x: 84, baseline: 456)

        let picture = try XCTUnwrap(b.image?.cropping(to: CGRect(x: 0, y: 0, width: 1280, height: 640)))
        try NSBitmapImageRep(cgImage: picture).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    }

    /// Set JUNGLE_DESKTOP to a path to see this Mac's own desktop files, laid out
    /// in a grid, drawn through the real overlay.
    func testDesktopPicture() throws {
        guard let path = ProcessInfo.processInfo.environment["JUNGLE_DESKTOP"] else { throw XCTSkip("no JUNGLE_DESKTOP") }
        let desktop = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask)[0]
        let files = try FileManager.default.contentsOfDirectory(at: desktop, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)
        let store = IconShapeStore {}
        let limit = Date().addingTimeInterval(10)
        while files.contains(where: { store.shape(for: $0, version: .distantPast) == nil }), Date() < limit {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        let screen = try XCTUnwrap(NSScreen.screens.first), view = OverlayView(screen: screen)
        let w = 150.0 * Double(files.count), h = 450.0, k = 2.0
        let ctx = CGContext(data: nil, width: Int(w * k), height: Int(h * k), bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.scaleBy(x: k, y: k); ctx.setFillColor(.hex(0x7D7596)); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.translateBy(x: 0, y: h - screen.frame.height)
        var items: [PlantItem] = []
        for (row, style) in ArtStyle.allCases.enumerated() {
            for (n, file) in files.enumerated() {
                let shape = try XCTUnwrap(store.shape(for: file, version: .distantPast))
                let frame = CGRect(x: Double(n) * 150 + 43, y: Double(row) * 150 + 50, width: 64, height: 64)
                ctx.draw(shape.mask, in: CGRect(x: frame.minX, y: screen.frame.height - frame.maxY, width: 64, height: 64))
                items.append(PlantItem(id: "\(row)\(n)", frame: frame, days: [102, 100, 130, 40, 14][n % 5], style: style,
                                       plant: Plant(seed: stableHash(file.lastPathComponent), shape: shape)))
            }
        }
        view.items = items
        let start = Date()
        for i in items { _ = PlantPainter.image(i.plant, days: 130, style: i.style, scale: 2, moment: .bloom(t: 0.4, squirrel: true)) }
        print("average frame: \(Date().timeIntervalSince(start) * 1000 / Double(items.count)) ms")
        for l in view.layer?.sublayers ?? [] { ctx.draw(l.contents as! CGImage, in: l.frame) }
        try NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    }
}
