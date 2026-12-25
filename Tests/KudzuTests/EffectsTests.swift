import AppKit
import XCTest
@testable import Kudzu

final class EffectsTests: XCTestCase {
    /// A disk, or a stack whose files can't be told apart.
    func testIconsItKnowsNothingAboutBelongToFinder() {
        let disk = CGRect(x: 500, y: 60, width: 64, height: 64), b = Backdrop(.snow, .botanical, size: CGSize(width: 1200, height: 700), floor: 40, pixelsPerPoint: 1)
        b.show([BackdropIcon(id: "disk", frame: disk, shape: nil)]) { $0 }
        XCTAssertNil(b.target(at: CGPoint(x: 532, y: 62))); XCTAssertNil(b.target(at: CGPoint(x: 532, y: 42)), "its name")
        XCTAssertNotNil(b.target(at: CGPoint(x: 700, y: 42)))
        XCTAssertFalse(b.spans().contains { $0.contains(532) }, "nobody walks over it")
    }

    private let icon = BackdropIcon(id: "a", frame: CGRect(x: 900, y: 500, width: 64, height: 64), shape: .stack)

    private func backdrop(_ scene: Scene, _ world: World, _ effects: Effects) -> Backdrop {
        let garden = Garden(); garden[scene] = [.init(x: 0.25, down: 20, seed: 7)]
        let b = Backdrop(scene, .botanical, size: CGSize(width: 1200, height: 700), floor: 40, pixelsPerPoint: 1, garden: garden, world: world, effects: effects)
        b.show([icon]) { $0 }
        return b
    }

    private func pixels(_ b: Backdrop) throws -> [UInt8] {
        let w = 600, h = 350
        var data = [UInt8](repeating: 0, count: w * h * 4)
        try data.withUnsafeMutableBytes { p in
            let c = try XCTUnwrap(CGContext(data: p.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            c.scaleBy(x: 0.5, y: 0.5); b.back.render(in: c); b.front.render(in: c)
        }
        return data
    }
    private func count(_ l: CALayer) -> Int { 1 + (l.sublayers ?? []).map(count).reduce(0, +) }

    func testEverythingOffDrawsNothing() throws {
        for scene in Scene.allCases {
            for light in World.Light.allCases {
                let b = backdrop(scene, World(light: light, thirsty: false, hot: light == .day, crowded: true, webs: 3), [])
                b.setMoving(true)
                XCTAssertFalse(try pixels(b).contains { $0 != 0 }, "\(scene) \(light)")
                XCTAssertEqual(b.front.sublayers?.first?.sublayers?.count ?? 0, 0, "\(scene): nothing moves")
                for y in stride(from: 1.0, to: 700, by: 60) { XCTAssertNil(b.target(at: pt(300, y))) }
            }
        }
    }

    /// Switching off one thing takes that away, wherever it would have been.
    func testEachSwitchTakesSomethingAway() throws {
        let night = World(light: .night)
        let still: [(Effect, Scene, World)] = [
            (.hills, .forest, World()), (.props, .forest, World()), (.residents, .forest, World()), (.toppings, .snow, World()), (.volcano, .jungle, World()), (.plant, .forest, World()),
            (.light, .forest, night), (.sunset, .forest, World(light: .dusk)), (.sunset, .ocean, World(light: .dawn)), (.darkness, .forest, night), (.moon, .forest, night), (.owl, .forest, night), (.sleeper, .forest, night), (.glow, .forest, night),
            (.battery, .forest, World(thirsty: true)), (.heat, .snow, World(hot: true)), (.disk, .forest, World(crowded: true)), (.webs, .forest, World(webs: 3))]
        for (e, scene, world) in still {
            XCTAssertNotEqual(try pixels(backdrop(scene, world, .all)), try pixels(backdrop(scene, world, Effects.all.subtracting([e]))), "\(e)")
        }
        let moving: [(Effect, Scene, World)] = [(.drift, .snow, World()), (.fireflies, .forest, night), (.butterflies, .spring, World()), (.fish, .ocean, World()), (.roller, .desert, World()), (.glow, .ocean, night), (.volcano, .jungle, World(hot: true))]
        for (e, scene, world) in moving {
            let with = backdrop(scene, world, .all), without = backdrop(scene, world, Effects.all.subtracting([e]))
            with.setMoving(true); without.setMoving(true)
            XCTAssertGreaterThan(count(with.front), count(without.front), "\(e)")
        }
    }

    func testClicksGoToFinderWhenTheyWouldDoNothing() {
        let p = pt(560, 45), all = backdrop(.forest, World(), .all), noPlanting = backdrop(.forest, World(), Effects.all.subtracting([.plant])), looking = backdrop(.forest, World(), Effects.all.subtracting([.plant, .shake]))
        XCTAssertEqual(all.target(at: p), .ground)
        XCTAssertNil(noPlanting.target(at: p))
        for x in stride(from: 0.0, to: 1200, by: 20) { for y in stride(from: 0.0, to: 400, by: 20) { XCTAssertNil(looking.target(at: pt(x, y))) } }
        if !looking.calm { XCTAssertTrue(looking.canBrush(at: p), "still sways") }
        XCTAssertFalse(backdrop(.forest, World(), Effects.all.subtracting([.brush])).canBrush(at: p))
        XCTAssertEqual(noPlanting.garden[.forest].count, 1, "what was planted is kept for later")
    }

    func testSwitchingOneOffTakesWhatNeedsItAlong() {
        var s = Switches()
        XCTAssertEqual(s.effects, .all)
        s[.light] = false
        XCTAssertEqual(Effects.all.subtracting(s.effects), [.light, .sunset, .darkness, .moon, .owl, .sleeper, .glow, .fireflies])
        XCTAssertEqual(s.missing(.moon), .light)
        s[.light] = true
        XCTAssertEqual(s.effects, .all, "and brings it back")
    }

    func testTheSkyGoesWithTheGround() {
        func skies(_ light: World.Light, _ effects: Effects) -> Int { (backdrop(.jungle, World(light: light), effects).back.sublayers ?? []).filter { $0 is CAGradientLayer }.count }
        var s = Switches()
        for light in [World.Light.dawn, .dusk, .night] { XCTAssertEqual(skies(light, s.effects), 1) }
        s[.hills] = false
        for light in World.Light.allCases { XCTAssertEqual(skies(light, s.effects), 0, "\(light)") }
        s[.hills] = true; s[.sunset] = false
        XCTAssertEqual(skies(.dusk, s.effects), 0); XCTAssertEqual(skies(.night, s.effects), 1)
    }

    /// Settings lists exactly what a scenery has.
    func testNamesMatchWhatEachSceneryHas() {
        for scene in Scene.allCases {
            XCTAssertEqual(Effect.toppings.name(in: scene) != nil, BackdropPainter.hasTopping(scene), "\(scene)")
            XCTAssertEqual(Effect.drift.name(in: scene) != nil, !BackdropPainter.drifts(scene, .botanical).isEmpty, "\(scene)")
            for (list, world) in [(Effect.byDay, World()), ([.sunset], World(light: .dusk)), (Effect.byNight.filter { $0 != .sunset }, World(light: .night))] {
                for e in list where e != .toppings {
                    let with = backdrop(scene, world, .all), without = backdrop(scene, world, Effects.all.subtracting([e]))
                    with.setMoving(true); without.setMoving(true)
                    let differs = count(with.front) != count(without.front) || count(with.back) != count(without.back) || (with.ground.contents == nil) != (without.ground.contents == nil)
                    XCTAssertEqual(e.name(in: scene) != nil, differs, "\(e) in \(scene)")
                }
            }
        }
    }

    func testEarlierChoicesCarryOver() throws {
        let name = "app.kudzu.tests.old", store = try XCTUnwrap(UserDefaults(suiteName: name))
        store.removePersistentDomain(forName: name)
        defer { store.removePersistentDomain(forName: name) }
        XCTAssertEqual(Settings(store: store).effects, .all)
        store.set(false, forKey: "squirrels"); store.set(false, forKey: "windows"); store.set(true, forKey: "ground")
        let s = Settings(store: store)
        XCTAssertEqual(Effects.all.subtracting(s.effects), [.peeks, .settle, .land, .run, .hop])
        s.switches = Switches(off: ["darkness"])
        XCTAssertFalse(Settings(store: store).effects.contains(.darkness)); XCTAssertTrue(Settings(store: store).effects.contains(.sunset), "chosen since it has its own switch")
        store.removeObject(forKey: "knowsSunset")
        XCTAssertFalse(Settings(store: store).effects.contains(.sunset), "it used to be the same switch")
        s.switches = Switches()
        XCTAssertEqual(Settings(store: store).effects, .all, "the new choice wins")
    }
}
