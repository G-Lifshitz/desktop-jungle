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
                       [.snow, .snow, .spring, .spring, .spring, .summer, .summer, .summer, .autumn, .autumn, .autumn, .snow])
        XCTAssertEqual(try scene(12, south: true), .summer)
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
        first.scenery = .ocean; first.style = .pixel; first.switches[.peeks] = false
        XCTAssertEqual(changes, 3)
        let second = Settings(store: store)
        XCTAssertEqual(second.scenery, .ocean); XCTAssertEqual(second.style, .pixel); XCTAssertFalse(second.effects.contains(.peeks)); XCTAssertTrue(second.effects.contains(.run))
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

    // MARK: The ground

    private func ground(_ scene: Scene, _ icons: [CGRect] = [], garden: Garden = Garden(), style: ArtStyle = .botanical) -> Backdrop {
        let b = Backdrop(scene, style, size: CGSize(width: 1200, height: 700), floor: 40, pixelsPerPoint: 1, garden: garden)
        b.show(icons.enumerated().map { BackdropIcon(id: "\($0)", frame: $1, shape: .stack) }) { $0 }
        return b
    }

    func testOnlyTheGroundTakesClicks() throws {
        for scene in Scene.allCases {
            let b = ground(scene, [CGRect(x: 600, y: 90, width: 64, height: 64)])
            XCTAssertEqual(b.target(at: pt(300, 20)), .ground, "\(scene)")
            XCTAssertNil(b.target(at: pt(300, 500)), "\(scene): empty desktop belongs to Finder")
            XCTAssertNil(b.target(at: pt(632, 120)), "\(scene): so do icons")
            XCTAssertNil(b.target(at: pt(632, 60)), "\(scene): and their names")
            // Something standing up can be hit, but not the gaps in its picture's corners.
            let (i, l) = try XCTUnwrap(b.props.enumerated().first { !$1.1.isHidden }.map { ($0, $1.1) })
            let hits = stride(from: l.frame.minY + 20, to: l.frame.maxY, by: 6).filter { y in
                stride(from: l.frame.minX, to: l.frame.maxX, by: 6).contains { b.target(at: pt($0, y)) == .prop(i) }
            }
            XCTAssertFalse(hits.isEmpty, "\(scene)")
            XCTAssertNil(b.target(at: pt(l.frame.minX + 1, l.frame.maxY - 1)), "\(scene)")
        }
    }

    func testClickingPlantsAndPicks() throws {
        let name = "app.desktopjungle.tests.garden", store = try XCTUnwrap(UserDefaults(suiteName: name))
        store.removePersistentDomain(forName: name)
        defer { store.removePersistentDomain(forName: name) }
        let b = ground(.forest, garden: Garden(store: store, display: "a"))
        XCTAssertTrue(b.press(at: pt(400, 30)))
        XCTAssertEqual(b.sprouts.count, 1)
        let frame = b.sprouts[0].1.frame
        XCTAssertEqual(frame.midX, 400, accuracy: 0.5); XCTAssertEqual(frame.minY, 27, accuracy: 0.5)
        // It's still there after a restart, on this display and in this scenery only.
        XCTAssertEqual(ground(.forest, garden: Garden(store: store, display: "a")).sprouts.first?.1.frame, frame)
        XCTAssertTrue(ground(.forest, garden: Garden(store: store, display: "b")).sprouts.isEmpty)
        XCTAssertTrue(ground(.desert, garden: Garden(store: store, display: "a")).sprouts.isEmpty)
        // An icon that arrives there hides it, and none can be planted under one.
        let icon = CGRect(x: 368, y: 60, width: 64, height: 64), covered = ground(.forest, [icon], garden: Garden(store: store, display: "a"))
        XCTAssertTrue(covered.sprouts[0].1.isHidden)
        XCTAssertFalse(covered.press(at: pt(400, 10)))
        // The second half of a double-click leaves it; another click picks it.
        let stem = pt(400, 36)
        XCTAssertEqual(b.target(at: stem), .sprout(0))
        XCTAssertFalse(b.press(at: stem, again: true)); XCTAssertEqual(b.sprouts.count, 1)
        XCTAssertTrue(b.press(at: stem)); XCTAssertTrue(b.sprouts.isEmpty)
        XCTAssertTrue(Garden(store: store, display: "a")[.forest].isEmpty)
        for i in 0..<60 { b.garden[.forest] += [Garden.Sprout(x: Double(i) / 60, down: 0, seed: 1)] }
        XCTAssertEqual(b.garden[.forest].count, Garden.most)
    }

    func testPlayingLeavesNothingBehind() {
        var played: [(Backdrop, Int?, Int?)] = []
        for scene in Scene.allCases {
            let b = ground(scene), layers = b.front.sublayers?.count, behind = b.back.sublayers?.count
            played.append((b, layers, behind))
            for (i, p) in b.props.enumerated() where !p.1.isHidden {
                for y in stride(from: p.1.frame.minY, to: p.1.frame.maxY, by: 9) where b.target(at: pt(p.1.frame.midX, y)) == .prop(i) { b.press(at: pt(p.1.frame.midX, y)); break }
            }
            for x in stride(from: 100.0, to: 500, by: 30) { b.brush(from: pt(x - 30, 20), to: pt(x, 20)) }
            if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { XCTAssertGreaterThan(b.front.sublayers?.count ?? 0, layers ?? 0, "\(scene)") }
        }
        RunLoop.main.run(until: Date().addingTimeInterval(3))
        for (b, layers, behind) in played {
            XCTAssertEqual(b.front.sublayers?.count, layers, "\(b.scene)"); XCTAssertEqual(b.back.sublayers?.count, behind, "\(b.scene)")
        }
    }

    func testTheOverlayPassesClicksToTheGround() throws {
        let screen = try XCTUnwrap(NSScreen.screens.first), window = OverlayWindow(screen: screen), view = window.overlayView
        XCTAssertTrue(window.ignoresMouseEvents, "click-through until the pointer is on the ground")
        view.setBackdrop([], scene: .forest, style: .botanical)
        view.clearGarden()
        defer { view.clearGarden() }
        let spot = pt(screen.frame.midX, 6)
        XCTAssertTrue(view.isPlayable(at: pt(screen.frame.minX + spot.x, screen.frame.minY + spot.y)))
        XCTAssertFalse(view.isPlayable(at: pt(screen.frame.midX, screen.frame.midY)))
        func send(_ type: NSEvent.EventType, clicks: Int = 1) throws {
            window.sendEvent(try XCTUnwrap(NSEvent.mouseEvent(with: type, location: spot, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: clicks, pressure: 1)))
        }
        window.orderFrontRegardless()   // AppKit drops clicks for windows that aren't on screen
        defer { window.orderOut(nil) }
        try send(.leftMouseDown); try send(.leftMouseUp)
        XCTAssertTrue(view.hasGarden)
        XCTAssertFalse(window.canBecomeKey)
        let play = GroundPlay()
        play.show([window]); play.show([])
        XCTAssertTrue(window.ignoresMouseEvents, "switched off, it's click-through again")
    }

    /// A display to the left of the main one, and lower.
    private final class SecondScreen: NSScreen {
        override var frame: NSRect { NSRect(x: -1200, y: -300, width: 1200, height: 800) }
        override var visibleFrame: NSRect { NSRect(x: -1200, y: -300, width: 1200, height: 775) }
        override var backingScaleFactor: CGFloat { 1 }
        override var deviceDescription: [NSDeviceDescriptionKey: Any] { [:] }
    }

    func testEachDisplayHasItsOwnGround() throws {
        let top = try XCTUnwrap(NSScreen.screens.first).frame.height, view = OverlayView(screen: SecondScreen())
        // Finder's coordinates count down from the top of the main display.
        let icon = CGRect(x: -400, y: top - (-100) - 64, width: 64, height: 64)
        view.setBackdrop([BackdropIcon(id: "a", frame: icon, shape: .stack)], scene: .forest, style: .botanical)
        XCTAssertTrue(view.isPlayable(at: pt(-600, -298)))
        XCTAssertFalse(view.isPlayable(at: pt(600, 2)), "that's the other display")
        XCTAssertFalse(view.isPlayable(at: pt(-368, -68)), "Finder's icon")
        XCTAssertFalse(view.isPlayable(at: pt(-600, 200)))
        let perch = PerchView(screen: SecondScreen())
        perch.show([(Perch(window: 1, left: -900, right: -300, y: top - 100), 1), (Perch(window: 2, left: 100, right: 900, y: 300), 1)], scene: .snow, style: .paper, shaken: [], moving: false)
        XCTAssertEqual(perch.layer?.sublayers?.map(\.frame.minX), [300])
        XCTAssertEqual(try XCTUnwrap(perch.layer?.sublayers?.first).frame.minY, 400 - PerchPainter.below)
    }

    func testTwoDisplaysKeepTheirOwnPlants() throws {
        let name = "app.desktopjungle.tests.garden", store = try XCTUnwrap(UserDefaults(suiteName: name))
        store.removePersistentDomain(forName: name)
        defer { store.removePersistentDomain(forName: name) }
        Garden(store: store, display: "1200x800")[.forest] = [.init(x: 0.5, down: 4, seed: 1)]   // an earlier version's
        let a = Garden(store: store, display: "A", before: "1200x800"), b = Garden(store: store, display: "B", before: "1200x800")
        XCTAssertEqual(a[.forest].count, 1)
        a[.forest] = []; b[.forest].append(.init(x: 0.2, down: 4, seed: 2))
        XCTAssertEqual(Garden(store: store, display: "A", before: "1200x800")[.forest].count, 0)
        XCTAssertEqual(Garden(store: store, display: "B")[.forest].count, 2)
    }

    func testSettingsWindowIsNamedAfterItsPage() throws {
        let name = "app.desktopjungle.tests.title", store = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { store.removePersistentDomain(forName: name) }
        let window = SettingsWindow(settings: Settings(store: store), page: .scenery)
        XCTAssertEqual(window.title, "Scenery")
        (window.contentViewController as? NSTabViewController)?.selectedTabViewItemIndex = 3
        XCTAssertEqual(window.title, "Reactions")
    }

    func testWindowTopsClearUpAfterThemselves() throws {
        let screen = try XCTUnwrap(NSScreen.screens.first), view = PerchView(screen: screen)
        let edge = Perch(window: 7, left: 200, right: 420, y: 300), moved = Perch(window: 7, left: 240, right: 460, y: 340)
        func layers() -> Int { view.layer?.sublayers?.count ?? 0 }
        view.show([(edge, 1)], scene: .autumn, style: .botanical, shaken: [], moving: true)
        XCTAssertEqual(layers(), 2, "what lies there, and what's falling")
        XCTAssertEqual(try XCTUnwrap(view.layer?.sublayers?.last).frame.minY, screen.frame.height - 300 - PerchPainter.below, accuracy: 0.5)
        view.run(on: edge, scene: .autumn, style: .botanical)
        XCTAssertEqual(layers(), 3)
        // Moving the window sends the runner away and shakes everything off.
        view.show([], scene: .autumn, style: .botanical, shaken: [7], moving: true)
        XCTAssertEqual(layers(), 1)
        view.show([(moved, 0)], scene: .autumn, style: .botanical, shaken: [], moving: false)
        view.run(on: moved, scene: .autumn, style: .botanical)
        RunLoop.main.run(until: Date().addingTimeInterval(4.6))
        XCTAssertEqual(layers(), 1, "only the empty strip is left")
        view.clear(); XCTAssertEqual(layers(), 0)
    }

    /// Set JUNGLE_SPROUTS to a path to get a picture of what can be planted and shaken loose.
    func testSproutPicture() throws {
        for style in ArtStyle.allCases { for scene in Scene.allCases {
            for seed in 1...12 { XCTAssertFalse(isEmpty(SproutPainter.sprout(scene, seed: UInt32(seed), style: style, scale: 1)), "\(scene) \(style) \(seed)") }
            XCTAssertFalse(isEmpty(SproutPainter.treat(scene, style: style, scale: 1)))
        } }
        guard let path = ProcessInfo.processInfo.environment["JUNGLE_SPROUTS"] else { throw XCTSkip("no JUNGLE_SPROUTS") }
        let out = try XCTUnwrap(Brush(width: 1400, height: 80 * Double(Scene.allCases.count), scale: 1))
        out.fill(CGPath(rect: CGRect(x: 0, y: 0, width: 1400, height: 1000), transform: nil), .hex(0x6E86A6))
        for (row, scene) in Scene.allCases.enumerated() {
            for (c, style) in [ArtStyle.botanical, .pixel].enumerated() {
                let x = Double(c) * 700, y = Double(row) * 80 + 4
                for i in 0..<8 { out.draw(try XCTUnwrap(SproutPainter.sprout(scene, seed: UInt32(i * 77 + 3), style: style, scale: 2)), x: x + Double(i) * 78, y: y, width: 76, height: 72) }
                out.draw(try XCTUnwrap(SproutPainter.treat(scene, style: style, scale: 2)), x: x + 640, y: y + 40, size: 24)
            }
        }
        try NSBitmapImageRep(cgImage: XCTUnwrap(out.image)).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    }

    func testOnlyVisiblePartsOfWindowTopsCount() {
        func window(_ id: CGWindowID, _ x: Double, _ y: Double, _ w: Double, _ h: Double, ordinary: Bool = true) -> OpenWindow {
            OpenWindow(id: id, frame: CGRect(x: x, y: y, width: w, height: h), ordinary: ordinary)
        }
        // A window in front covers the middle of another's edge.
        let split = WindowTops.perches([window(1, 400, 50, 300, 400), window(2, 100, 100, 1000, 600)])
        XCTAssertEqual(split, [Perch(window: 1, left: 408, right: 692, y: 50), Perch(window: 2, left: 108, right: 397, y: 100), Perch(window: 2, left: 703, right: 1092, y: 100)])
        // One behind doesn't, and one that's lower down doesn't either.
        XCTAssertEqual(WindowTops.perches([window(2, 100, 100, 1000, 600), window(1, 400, 50, 300, 400)]).filter { $0.window == 2 }.count, 1)
        XCTAssertEqual(WindowTops.perches([window(1, 400, 300, 300, 200), window(2, 100, 100, 1000, 600)]).filter { $0.window == 2 }.count, 1)
        // Palettes cover, but nothing sits on them. Fully covered edges and tiny windows are left alone.
        XCTAssertEqual(WindowTops.perches([window(3, 0, 80, 2000, 100, ordinary: false), window(2, 100, 100, 1000, 600)]), [])
        XCTAssertEqual(WindowTops.perches([window(4, 0, 0, 150, 300)]), [])
    }

    func testAnimalsJumpOnlyToWindowsTheyCanReach() throws {
        let a = Perch(window: 1, left: 100, right: 500, y: 400)
        func lands(_ q: Perch, right: Bool = true) -> Double? { WindowTops.leaps(from: a, right: right, to: [a, q]).first?.x }
        XCTAssertEqual(lands(Perch(window: 2, left: 600, right: 1000, y: 300)), 626)
        XCTAssertEqual(lands(Perch(window: 2, left: 300, right: 1000, y: 500)), 524, "one that runs on underneath")
        XCTAssertNil(lands(Perch(window: 2, left: 600, right: 1000, y: 100)), "too high")
        XCTAssertNil(lands(Perch(window: 2, left: 900, right: 1300, y: 400)), "too far")
        XCTAssertNil(lands(Perch(window: 2, left: 600, right: 700, y: 400)), "too narrow")
        XCTAssertNil(lands(Perch(window: 2, left: 600, right: 1000, y: 300), right: false), "the other way")
        XCTAssertNil(lands(a))
        // And one that runs there, jumps, and is gone in the end.
        let view = PerchView(screen: SecondScreen()), top = try XCTUnwrap(NSScreen.screens.first).frame.height
        let p = Perch(window: 1, left: -1100, right: -870, y: top - 100), q = Perch(window: 2, left: -820, right: -590, y: top - 160)
        view.show([(p, 0), (q, 0)], scene: .forest, style: .paper, shaken: [], moving: true)
        let still = view.layer?.sublayers?.count
        view.run(on: p, scene: .forest, style: .paper, hops: 1)
        var leapt = false
        let limit = Date().addingTimeInterval(12)
        while view.isRunning, Date() < limit {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            if view.layer?.sublayers?.contains(where: { $0.zPosition == 3 }) == true { leapt = true }
        }
        XCTAssertTrue(leapt); XCTAssertFalse(view.isRunning)
        XCTAssertEqual(view.layer?.sublayers?.count, still)
    }

    /// Whatever stands on the ground has to fit in its picture. The bottom is in the ground.
    func testNothingOnTheGroundIsCutOff() throws {
        for scene in Scene.allCases { for style in ArtStyle.allCases { for (i, prop) in BackdropPainter.props(scene).enumerated() {
            let image = try XCTUnwrap(PixelArt.draw(width: prop.width, height: prop.height, origin: 0, style: style, scale: 2) { prop.draw($0, style) })
            let w = image.width, h = image.height
            var bytes = [UInt8](repeating: 0, count: w * h * 4)
            CGContext(data: &bytes, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            func solid(_ x: Int, _ y: Int) -> Bool { bytes[(y * w + x) * 4 + 3] > 128 }
            // Ferns and pines may touch the side right at the bottom, where the grass is.
            let sides = 0..<Int(Double(h) * 0.9)
            XCTAssertFalse((0..<w).contains { solid($0, 0) }, "\(scene) \(style) \(i) top")
            XCTAssertFalse(sides.contains { solid(0, $0) }, "\(scene) \(style) \(i) left")
            XCTAssertFalse(sides.contains { solid(w - 1, $0) }, "\(scene) \(style) \(i) right")
        } } }
    }

    func testThingsGatherSlowlyAndNeverRearrange() throws {
        let levels = [0, 10, 60, 120, 300].map { PerchKeeper.level(after: $0) }
        XCTAssertEqual(levels, levels.sorted()); XCTAssertEqual(levels.first, 0); XCTAssertEqual(levels.last, 1)
        for style in ArtStyle.allCases {
            for scene in Scene.allCases {
                func strip(_ level: Double) -> CGImage? { PerchPainter.strip(scene, width: 600, level: level, seed: 9, style: style, scale: 1) }
                XCTAssertFalse(isEmpty(strip(1)), "\(scene) \(style)")
                XCTAssertNotEqual(bytes(strip(0.25)), bytes(strip(1)), "\(scene) \(style)")
                XCTAssertEqual(bytes(strip(0.7)), bytes(strip(0.7)))
                XCTAssertFalse(isEmpty(PerchPainter.runner(scene, .run, style: style, scale: 1)))
            }
        }
    }

    /// Set JUNGLE_POSES to a path to get a picture of every animal's poses.
    func testEveryAnimalMoves() throws {
        for style in ArtStyle.allCases { for scene in Scene.allCases {
            let all = PerchPainter.Pose.allCases.map { bytes(PerchPainter.runner(scene, $0, style: style, scale: 1)) }
            XCTAssertEqual(Set(all).count, all.count, "\(scene) \(style): every pose looks different")
        } }
        guard let path = ProcessInfo.processInfo.environment["JUNGLE_POSES"] else { throw XCTSkip("no JUNGLE_POSES") }
        let scenes: [Scene] = [.jungle, .forest, .desert, .snow, .ocean, .spring], z = 1.5
        let out = try XCTUnwrap(Brush(width: 21 * 72 * z / 2 + 20, height: 6 * 60 * z * 2, scale: 1.2))
        out.fill(CGPath(rect: CGRect(x: 0, y: 0, width: 3000, height: 3000), transform: nil), .hex(0x6E86A6))
        for (row, scene) in scenes.enumerated() { for (s, style) in ArtStyle.allCases.enumerated() { for (i, pose) in PerchPainter.Pose.allCases.enumerated() {
            let n = s * 7 + i, x = Double(n % 11) * 72 * z * 0.95, y = (Double(row) * 2 + Double(n / 11)) * 56 * z + 6
            out.draw(try XCTUnwrap(PerchPainter.runner(scene, pose, style: style, scale: 3)), x: x, y: y, width: 72 * z, height: 52 * z)
        } } }
        try NSBitmapImageRep(cgImage: XCTUnwrap(out.image)).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    }

    /// Set JUNGLE_PERCH to a path to get a picture of what gathers on windows.
    func testPerchPicture() throws {
        guard let path = ProcessInfo.processInfo.environment["JUNGLE_PERCH"] else { throw XCTSkip("no JUNGLE_PERCH") }
        let w = 760.0, row = 92.0, scenes = Scene.allCases, out = try XCTUnwrap(Brush(width: w * 2, height: row * Double(scenes.count) + 10, scale: 1))
        out.fill(CGPath(rect: CGRect(x: 0, y: 0, width: 2000, height: 2000), transform: nil), .hex(0x6E86A6))
        for (i, scene) in scenes.enumerated() {
            for (c, (style, level)) in [(ArtStyle.botanical, 1.0), (.pixel, 1.0)].enumerated() {
                let x = Double(c) * w + 20, y = Double(i) * row + 52
                out.fill(CGPath(roundedRect: CGRect(x: x, y: y, width: w - 40, height: 36), cornerWidth: 9, cornerHeight: 9, transform: nil), .hex(0x26282C))
                for (k, pose) in [PerchPainter.Pose.run, .stop].enumerated() {
                    out.draw(try XCTUnwrap(PerchPainter.runner(scene, pose, style: style, scale: 1.7)), x: x + 420 + Double(k) * 90, y: y - 52 * 0.85 + 4, width: 72 * 0.85, height: 52 * 0.85)
                }
                out.draw(try XCTUnwrap(PerchPainter.strip(scene, width: w - 56, level: level, seed: 9, style: style, scale: 2)), x: x + 8, y: y - 30, width: w - 56, height: 44)
            }
        }
        try NSBitmapImageRep(cgImage: XCTUnwrap(out.image)).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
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
                if scene == .desert || scene == .summer { out.draw(BackdropPainter.roller(scene, style, scale: 1.6 * k)!, x: 430, y: top + 262, width: 51, height: 51) }
            }
            try NSBitmapImageRep(cgImage: XCTUnwrap(out.image)).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: folder + "/\(scene).png"))
        }
    }

    /// Set JUNGLE_SETTINGS to a folder to get pictures of the settings window.
    func testSettingsPictures() throws {
        guard let folder = ProcessInfo.processInfo.environment["JUNGLE_SETTINGS"] else { throw XCTSkip("no JUNGLE_SETTINGS") }
        let name = "app.desktopjungle.tests.picture", store = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { store.removePersistentDomain(forName: name) }
        for page in SettingsWindow.Page.allCases {
            let window = SettingsWindow(settings: Settings(store: store), page: page)
            window.orderFrontRegardless()
            RunLoop.main.run(until: Date().addingTimeInterval(0.8))
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            p.arguments = ["-x", "-o", "-l\(window.windowNumber)", "\(folder)/\(page.rawValue).png"]
            try p.run(); p.waitUntilExit()
            window.orderOut(nil)
        }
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
