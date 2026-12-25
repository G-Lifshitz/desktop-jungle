import AppKit
import XCTest
@testable import Kudzu

final class WorldTests: XCTestCase {
    func testWindowsRestWhenTheMacNeedsTo() {
        let keeper = PerchKeeper(), usual = keeper.canMove
        defer { keeper.show(nil) }
        for (world, effects, rests) in [(World(thirsty: true), Effects.all, true), (World(hot: true), .all, true), (World(crowded: true), .all, false), (World(hot: true), Effects.all.subtracting([.heat]), false)] {
            keeper.show((.snow, .botanical, effects), world: world)
            XCTAssertEqual(keeper.canMove, rests ? false : usual)
        }
    }

    private func backdrop(_ scene: Scene, _ world: World, _ style: ArtStyle = .botanical, icons: [CGRect] = []) -> Backdrop {
        let b = Backdrop(scene, style, size: CGSize(width: 1512, height: 900), floor: 60, pixelsPerPoint: 1, world: world)
        b.show(icons.enumerated().map { BackdropIcon(id: "\($0)", frame: $1, shape: .stack) }) { $0 }
        return b
    }

    func testLightFollowsTheClockAndTheSeason() throws {
        var c = Calendar(identifier: .gregorian); c.timeZone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        func light(_ month: Int, _ hour: Int, south: Bool = false) throws -> World.Light {
            World.light(at: try XCTUnwrap(c.date(from: DateComponents(year: 2026, month: month, day: 21, hour: hour))), calendar: c, south: south)
        }
        for m in 1...12 { XCTAssertEqual(try light(m, 13), .day); XCTAssertEqual(try light(m, 1), .night) }
        XCTAssertEqual(try light(12, 20), .night); XCTAssertEqual(try light(6, 19), .day)
        XCTAssertEqual(try light(12, 19, south: true), .day); XCTAssertEqual(try light(6, 19, south: true), .night)
        // Every day has all four, in order.
        for m in [1, 4, 6, 10] {
            var seen: [World.Light] = []
            for minute in stride(from: 0, to: 1440, by: 10) {
                let l = World.light(at: try XCTUnwrap(c.date(from: DateComponents(year: 2026, month: m, day: 5, hour: minute / 60, minute: minute % 60))), calendar: c, south: false)
                if seen.last != l { seen.append(l) }
            }
            XCTAssertEqual(seen, [.night, .dawn, .day, .dusk, .night], "month \(m)")
        }
    }

    func testMoonMatchesKnownOnes() throws {
        let f = ISO8601DateFormatter()
        func phase(_ s: String) throws -> Double { World.moonPhase(try XCTUnwrap(f.date(from: s))) }
        XCTAssertEqual(cos(try phase("2024-04-08T18:21:00Z") * 2 * .pi), 1, accuracy: 0.02)   // solar eclipse
        XCTAssertEqual(try phase("2025-03-14T06:55:00Z"), 0.5, accuracy: 0.03)   // lunar eclipse
    }

    func testOneBusyMomentChangesNothing() {
        var e = Effort()
        for l in [0.9, 0.95, 0.9, 0.2, 0.9, 0.9, 0.9] { e.add(l) }
        XCTAssertFalse(e.hard)
        e.add(0.9); XCTAssertTrue(e.hard)
        for _ in 0..<9 { e.add(0.5) }
        XCTAssertTrue(e.hard, "not calm enough yet")
        for _ in 0..<4 { e.add(0.1) }
        XCTAssertFalse(e.hard)
        XCTAssertEqual([0, 2.9, 3, 7, 30].map(World.webs(afterDays:)), [0, 0, 1, 2, 3])
    }

    func testLowBatteryStopsMovementAndWilts() throws {
        try XCTSkipIf(ProcessInfo.processInfo.isLowPowerModeEnabled || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        let view = OverlayView(screen: try XCTUnwrap(NSScreen.screens.first))
        view.setBackdrop([], scene: .forest, style: .botanical, world: World(thirsty: true))
        view.updateMotion(visible: true)
        XCTAssertFalse(view.isMoving)
        view.setBackdrop([], scene: .forest, style: .botanical, world: World())
        view.updateMotion(visible: true)
        XCTAssertTrue(view.isMoving)
        let dry = backdrop(.forest, World(thirsty: true)), fine = backdrop(.forest, World())
        XCTAssertLessThan(dry.props[0].1.frame.height, fine.props[0].1.bounds.height)
        XCTAssertEqual(fine.props[0].1.frame.height, fine.props[0].1.bounds.height)
        XCTAssertEqual(dry.props[0].1.position, fine.props[0].1.position, "still rooted in the same spot")
    }

    func testEveryStateWorksEverywhereAndLeavesIconsAlone() throws {
        let icon = CGRect(x: 760, y: 130, width: 64, height: 64)
        for scene in Scene.allCases {
            for light in World.Light.allCases {
                for hot in [false, true] {
                    let b = backdrop(scene, World(light: light, hot: hot, crowded: true, webs: 3), icons: [icon])
                    b.setMoving(true)
                    let least = b.front.sublayers?.count
                    XCTAssertNil(b.target(at: pt(icon.midX, icon.midY)))
                    for e in b.extras where !e.layer.isHidden { XCTAssertFalse(e.layer.frame.insetBy(dx: 12, dy: 8).intersects(icon), "\(scene)") }
                    XCTAssertEqual(b.sleeper != nil, light == .night)
                    // Few enough to be cheap.
                    XCTAssertLessThan(count(b.back) + count(b.front), 330, "\(scene) \(light)")
                    b.setMoving(false)
                    XCTAssertEqual(b.front.sublayers?.count, least.map { $0 - 1 })
                }
            }
        }
    }
    private func count(_ l: CALayer) -> Int { 1 + (l.sublayers ?? []).map(count).reduce(0, +) }

    func testMomentsClearUp() throws {
        try XCTSkipIf(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        let all = Scene.allCases.map { backdrop($0, World(light: .night)) }
        let before = all.map { ($0.front.sublayers?.count, $0.planted.sublayers?.count ?? 0) }
        for b in all {
            let l = try XCTUnwrap(b.sleeper)
            let hit = stride(from: l.frame.minY, to: l.frame.maxY, by: 4).first { b.target(at: pt(l.frame.midX, $0)) == .sleeper }
            b.press(at: pt(l.frame.midX, try XCTUnwrap(hit, "\(b.scene)")))
            XCTAssertNil(b.sleeper); b.party(); b.perk(from: World(thirsty: true))   // not moving, so it runs off
        }
        RunLoop.main.run(until: Date().addingTimeInterval(6.6))
        for (b, was) in zip(all, before) {
            XCTAssertEqual(b.front.sublayers?.count, was.0, "\(b.scene)"); XCTAssertEqual(b.planted.sublayers?.count ?? 0, was.1 - 1, "\(b.scene): only the sleeper left")
        }
    }

    /// An icon put on top of the sleeper or the volcano takes the snores and smoke with it.
    func testNothingIsLeftBehindWhenAnIconCoversIt() throws {
        for (scene, world) in [(Scene.jungle, World(light: .night)), (.jungle, World(hot: true))] {
            let b = backdrop(scene, world), it = try XCTUnwrap(world.hot ? b.volcano : b.sleeper)
            b.setMoving(true)
            let busy = count(b.front)
            b.show([BackdropIcon(id: "a", frame: it.frame, shape: .stack)]) { $0 }
            XCTAssertTrue(it.isHidden); XCTAssertTrue(b.isMoving)
            XCTAssertEqual(count(b.front), busy - (world.hot ? 4 : 3), "\(world)")
        }
    }

    /// Set KUDZU_WORLD to a folder to get pictures of the scenery in every state.
    func testWorldPictures() throws {
        guard let folder = ProcessInfo.processInfo.environment["KUDZU_WORLD"] else { throw XCTSkip("no KUDZU_WORLD") }
        func save(_ name: String, _ list: [(Scene, World, ArtStyle)]) throws {
            let w = 1512.0, h = 900.0, k = 0.5, rows = (list.count + 1) / 2
            let ctx = CGContext(data: nil, width: Int(w * k) * 2, height: Int(h * k) * rows, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            for (i, (scene, world, style)) in list.enumerated() {
                let b = backdrop(scene, world, style)
                ctx.saveGState()
                ctx.translateBy(x: Double(i % 2) * w * k, y: Double(rows - 1 - i / 2) * h * k); ctx.scaleBy(x: k, y: k)
                ctx.setFillColor(.hex(0x7E97B5)); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h)); ctx.clip(to: CGRect(x: 0, y: 0, width: w, height: h))
                b.back.render(in: ctx); b.front.render(in: ctx)
                ctx.restoreGState()
            }
            try NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: folder + "/\(name).png"))
        }
        try save("lights", World.Light.allCases.map { (.forest, World(light: $0), .botanical) } + [(.desert, World(light: .night), .pixel), (.snow, World(light: .night), .paper), (.ocean, World(light: .night), .botanical), (.jungle, World(light: .night), .botanical)])
        try save("states", [(.jungle, World(), .botanical), (.jungle, World(hot: true), .botanical), (.forest, World(thirsty: true), .botanical), (.ocean, World(thirsty: true), .botanical), (.snow, World(hot: true), .botanical), (.desert, World(hot: true), .botanical), (.forest, World(crowded: true), .botanical), (.autumn, World(webs: 3), .botanical)])
        let out = try XCTUnwrap(Brush(width: 900, height: 230, scale: 2))
        out.fill(CGPath(rect: CGRect(x: 0, y: 0, width: 900, height: 230), transform: nil), .hex(0x3A4A78))
        for (i, scene) in Scene.allCases.enumerated() {
            out.draw(WorldPainter.animal(scene, hat: true, style: .botanical, scale: 3)!, x: Double(i) * 105, y: 4, width: 72 * 1.4, height: 74 * 1.4)
            out.draw(WorldPainter.animal(scene, asleep: true, style: .botanical, scale: 3)!, x: Double(i) * 105, y: 125, width: 72 * 1.4, height: 52 * 1.4)
        }
        try NSBitmapImageRep(cgImage: out.image!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: folder + "/animals.png"))
    }
}
