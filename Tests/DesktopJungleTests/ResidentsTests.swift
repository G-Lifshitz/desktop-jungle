import AppKit
import XCTest
@testable import DesktopJungle

final class ResidentsTests: XCTestCase {
    override func setUp() { Residents.restless = true }
    override func tearDown() { Residents.restless = false }

    private func backdrop(_ scene: Scene, _ world: World = World(), _ style: ArtStyle = .botanical, icons: [CGRect] = [], effects: Effects = .all) -> Backdrop {
        let b = Backdrop(scene, style, size: CGSize(width: 1512, height: 900), floor: 60, pixelsPerPoint: 1, world: world, effects: effects)
        b.show(icons.enumerated().map { BackdropIcon(id: "\($0)", frame: $1, shape: .stack) }) { $0 }
        return b
    }
    private func wait(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }

    func testTheyKeepOffIconsAndMakeRoomForThem() throws {
        let b = backdrop(.forest), r = try XCTUnwrap(b.residents)
        XCTAssertEqual(r.list.count, 2)
        let x = r.list[0].x, icon = CGRect(x: x - 32, y: 130, width: 64, height: 64)
        b.show([BackdropIcon(id: "a", frame: icon, shape: .stack)]) { $0 }
        for one in r.list {
            XCTAssertFalse(one.layer.isHidden)
            XCTAssertFalse(one.layer.frame.insetBy(dx: 12, dy: 6).intersects(icon.insetBy(dx: 0, dy: -30)))
            XCTAssertTrue(r.spans.contains { $0.contains(one.x) })
        }
        XCTAssertEqual(r.spans.count, 2, "one side and the other")
        // A desktop full of icons leaves no room at all.
        b.show((0..<20).map { BackdropIcon(id: "\($0)", frame: CGRect(x: Double($0) * 78, y: 130, width: 64, height: 64), shape: .stack) }) { $0 }
        XCTAssertTrue(r.list.allSatisfy(\.layer.isHidden)); XCTAssertNil(r.one(at: pt(x, 90)))
    }

    func testTheyMoveOnlyWhenThingsMayMove() throws {
        for scene in Scene.allCases {
            let b = backdrop(scene), r = try XCTUnwrap(b.residents)
            b.setMoving(true); wait(0.1)
            b.setMoving(false)
            XCTAssertFalse(r.isMoving)
            for one in r.list { XCTAssertNil(one.layer.animationKeys()); XCTAssertNil(one.body.animationKeys()) }
            let hot = backdrop(scene, World(hot: true)); hot.setMoving(true)
            XCTAssertEqual(hot.residents?.isMoving, false)
        }
    }

    func testClickingOneMakesItJump() throws {
        let b = backdrop(.jungle), r = try XCTUnwrap(b.residents), one = r.list[0], p = pt(one.layer.frame.midX, one.layer.frame.midY)
        XCTAssertEqual(b.target(at: p), .resident(0))
        XCTAssertNil(backdrop(.jungle, effects: Effects.all.subtracting([.shake])).target(at: p), "left to Finder")
        b.setMoving(true)
        XCTAssertFalse(b.press(at: p), "nothing planted")
        XCTAssertNotNil(one.layer.animation(forKey: "jump"))
        for _ in 0..<5 { b.press(at: p) }
        wait(1.2)
        XCTAssertEqual(r.list.count, 2)
        for one in r.list { XCTAssertTrue(r.spans.contains { $0.contains(one.x) }) }
    }

    func testTheyLookAtThePointer() throws {
        let b = backdrop(.spring), r = try XCTUnwrap(b.residents), one = r.list[0]
        b.setMoving(true)
        r.notice(pt(one.x + 120, one.layer.position.y + 20)); XCTAssertTrue(one.right)
        r.notice(pt(one.x - 120, one.layer.position.y + 20)); XCTAssertFalse(one.right)
        r.notice(pt(one.x + 900, 200)); XCTAssertFalse(one.right, "too far off to care")
        wait(5.2)
        let before = one.right, act = one.act
        if act == .rest { r.notice(pt(one.x + (before ? -120 : 120), one.layer.position.y + 20)); XCTAssertEqual(one.right, before, "seen enough") }
    }

    func testTheyComeAndEat() throws {
        let b = backdrop(.jungle), r = try XCTUnwrap(b.residents), still = b.planted.sublayers?.count
        r.drop(from: pt(700, 200)); XCTAssertEqual(r.food.count, 0, "nobody's moving")
        b.setMoving(true)
        for x in [560.0, 640, 1500] { r.drop(from: pt(x, 200)) }
        XCTAssertEqual(r.food.count, 3)
        for f in r.food { XCTAssertTrue(r.spans.contains { $0.contains(f.x) }) }
        b.setMoving(false); b.setMoving(true)   // interrupted, and none of it forgotten
        let limit = Date().addingTimeInterval(20)
        while !r.food.isEmpty, Date() < limit { wait(0.2) }
        XCTAssertEqual(r.food.count, 0); XCTAssertEqual(b.planted.sublayers?.count, still)
        for _ in 0..<20 { r.drop(from: pt(700, 200)) }
        XCTAssertEqual(r.food.count, Residents.most)
        let off = backdrop(.jungle, effects: Effects.all.subtracting([.feed])); off.setMoving(true)
        XCTAssertFalse(try XCTUnwrap(off.residents).canEat)
        XCTAssertFalse(try XCTUnwrap(backdrop(.jungle, World(light: .night)).residents).canEat, "asleep")
    }

    func testOneThatWasWokenGoesBackToSleep() throws {
        let b = backdrop(.desert, World(light: .night)), r = try XCTUnwrap(b.residents)
        XCTAssertEqual(r.list.count, 0)
        b.setMoving(true)
        let still = b.planted.sublayers?.count
        b.wake()
        XCTAssertEqual(r.list.count, 1); XCTAssertNil(b.sleeper); XCTAssertEqual(b.snores.count, 0)
        let limit = Date().addingTimeInterval(25)
        while b.sleeper == nil, Date() < limit { wait(0.2) }
        XCTAssertNotNil(b.sleeper); XCTAssertEqual(r.list.count, 0); XCTAssertEqual(b.snores.count, 3)
        XCTAssertEqual(b.planted.sublayers?.count, still)
    }

    /// Set JUNGLE_RESIDENTS to a folder to get pictures of them at home.
    func testResidentPictures() throws {
        guard let folder = ProcessInfo.processInfo.environment["JUNGLE_RESIDENTS"] else { throw XCTSkip("no JUNGLE_RESIDENTS") }
        for style in ArtStyle.allCases {
            let w = 1000.0, h = 230.0, k = 1.4, all = Scene.allCases, ctx = CGContext(data: nil, width: Int(w * k) , height: Int(h * k) * all.count, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            for (i, scene) in all.enumerated() {
                let b = Backdrop(scene, style, size: CGSize(width: w, height: h), floor: 14, pixelsPerPoint: 2)
                b.show([]) { $0 }
                b.setMoving(true); for x in [450.0, 480, 650] { b.residents?.drop(from: pt(x, 100)) }; b.setMoving(false)
                ctx.saveGState(); ctx.translateBy(x: 0, y: Double(all.count - 1 - i) * h * k); ctx.scaleBy(x: k, y: k)
                ctx.clip(to: CGRect(x: 0, y: 0, width: w, height: h)); ctx.setFillColor(.hex(0x7E97B5)); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
                b.back.render(in: ctx); b.front.render(in: ctx)
                ctx.restoreGState()
            }
            try NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: folder + "/\(style).png"))
        }
    }

    func testTheyStayWhereTheyAreWhenTheLightChanges() throws {
        let icon = CGRect(x: 540, y: 130, width: 64, height: 64), a = backdrop(.forest, icons: [icon]), b = backdrop(.forest, World(light: .dusk))
        let moved = try XCTUnwrap(a.residents?.list[0].x)
        XCTAssertNotEqual(b.residents?.list[0].x, moved)
        b.residents?.take(over: a.residents)
        XCTAssertEqual(try XCTUnwrap(b.residents?.list[0].x), moved, accuracy: 0.01)
    }
}
