import AppKit
import XCTest
@testable import Kudzu

final class FindTests: XCTestCase {
    /// Set KUDZU_FINDS to a path to get a picture of every rare find.
    func testEveryFindHasAPicture() throws {
        for scene in Scene.allCases { XCTAssertEqual(Find.all(in: scene).count, 3, "\(scene)") }
        XCTAssertEqual(Set(Find.allCases.map(\.name)).count, Find.allCases.count)
        for style in ArtStyle.allCases { for find in Find.allCases {
            let image = try XCTUnwrap(FindPainter.picture(find, style: style, scale: 1)), w = image.width, h = image.height, row = image.bytesPerRow
            let data = try XCTUnwrap(image.dataProvider?.data as Data?)
            func solid(_ x: Int, _ y: Int) -> Bool { data[y * row + x * 4 + 3] > 40 }
            XCTAssertTrue((0..<w).contains { solid($0, h - 6) }, "\(find) stands on the ground")
            XCTAssertFalse((0..<w).contains { solid($0, 0) } || (0..<h).contains { solid(0, $0) || solid(w - 1, $0) }, "\(find) \(style) isn't cut off")
        } }
        guard let path = ProcessInfo.processInfo.environment["KUDZU_FINDS"] else { throw XCTSkip("no KUDZU_FINDS") }
        let out = try XCTUnwrap(Brush(width: 12 * 88, height: 8 * 80, scale: 1.5))
        out.fill(CGPath(rect: CGRect(x: 0, y: 0, width: 2000, height: 2000), transform: nil), .hex(0x7E97B5))
        for (row, style) in ArtStyle.allCases.enumerated() { for (i, find) in Find.allCases.enumerated() {
            out.draw(try XCTUnwrap(FindPainter.picture(find, style: style, scale: 3)), x: Double(i % 12) * 88, y: Double(row * 2 + i / 12) * 80, width: 84, height: 76)
        } }
        for (i, find) in Find.allCases.enumerated() { out.draw(try XCTUnwrap(FindPainter.silhouette(find, style: .botanical, scale: 3)), x: Double(i % 12) * 88, y: Double(6 + i / 12) * 80, width: 84, height: 76) }
        try NSBitmapImageRep(cgImage: XCTUnwrap(out.image)).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    }

    private func backdrop(_ scene: Scene, _ world: World = World(), icons: [CGRect] = [], effects: Effects = .all) -> Backdrop {
        let b = Backdrop(scene, .botanical, size: CGSize(width: 1512, height: 900), floor: 60, pixelsPerPoint: 1, world: world, effects: effects)
        b.show(icons.enumerated().map { BackdropIcon(id: "\($0)", frame: $1, shape: .stack) }) { $0 }
        return b
    }

    func testClickingOneWritesItDown() throws {
        let b = backdrop(.ocean), journal = Journal(), still = b.planted.sublayers?.count, air = b.front.sublayers?.count
        b.onFind = { journal.add($0) }
        b.setMoving(true)
        XCTAssertTrue(b.offer(.octopus))
        XCTAssertFalse(b.offer(.seahorse), "one at a time")
        let v = try XCTUnwrap(b.visit), p = pt(v.layer.frame.midX, v.layer.frame.midY)
        XCTAssertEqual(b.target(at: p), .find)
        for one in b.residents?.list ?? [] { XCTAssertGreaterThan(abs(one.x - v.x), 69) }
        b.press(at: p)
        XCTAssertNil(b.visit); XCTAssertEqual(Array(journal.found.keys), [.octopus])
        XCTAssertNotEqual(b.target(at: p), .find, "only once")
        RunLoop.main.run(until: Date().addingTimeInterval(3.6))   // it fades with Reduce Motion on too
        XCTAssertEqual(b.planted.sublayers?.count, still); XCTAssertEqual(b.front.sublayers?.count, air.map { $0 + 1 }, "only what always moves")
    }

    func testTheyTurnUpWithoutMovingToo() throws {
        let b = backdrop(.snow), journal = Journal()
        b.onFind = { journal.add($0) }
        let find = try XCTUnwrap(Find.all(in: .snow).first)
        XCTAssertTrue(b.offer(find), "Reduce Motion is on")
        let l = try XCTUnwrap(b.visit).layer
        XCTAssertNil(l.animationKeys()); XCTAssertNil(l.sublayers)
        b.takeFind()
        XCTAssertEqual(Array(journal.found.keys), [find])
    }

    func testAPreviewDoesNotCount() {
        let b = backdrop(.desert), journal = Journal()
        b.onFind = { journal.add($0) }
        b.setMoving(true)
        XCTAssertTrue(b.offer(.lamp, counts: false))
        b.takeFind()
        XCTAssertTrue(journal.found.isEmpty)
    }

    func testTheyKeepOffIconsAndStayAwayWhenTheyShould() throws {
        let row = (0..<9).map { CGRect(x: 20 + Double($0) * 90, y: 130, width: 64, height: 64) }
        for _ in 0..<20 {
            let b = backdrop(.forest, icons: row); b.setMoving(true)
            XCTAssertTrue(b.offer(.deer))
            XCTAssertGreaterThan(try XCTUnwrap(b.visit).x, 800)
        }
        let b = backdrop(.forest); b.setMoving(true)
        XCTAssertFalse(b.offer(.fox) { _ in false }, "behind windows")
        XCTAssertTrue(b.offer(.fox))
        let on = try XCTUnwrap(b.visit).layer.frame
        b.show([BackdropIcon(id: "a", frame: on, shape: .stack)]) { $0 }
        XCTAssertNil(b.visit, "an icon was put there")
        for (world, effects) in [(World(hot: true), Effects.all), (World(), Effects.all.subtracting([.finds])), (World(), Effects.all.subtracting([.hills]).subtracting([.finds]))] {
            let b = backdrop(.jungle, world, effects: effects); b.setMoving(true)
            XCTAssertFalse(b.offer(.toucan))
        }
    }

    func testTheJournalIsKept() throws {
        let name = "app.kudzu.tests.journal", store = try XCTUnwrap(UserDefaults(suiteName: name))
        store.removePersistentDomain(forName: name)
        defer { store.removePersistentDomain(forName: name) }
        let day = Date(timeIntervalSince1970: 1_700_000_000), a = Journal(store: store)
        XCTAssertTrue(a.add(.camel, on: day)); XCTAssertFalse(a.add(.camel), "found already")
        XCTAssertEqual(Journal(store: store).found, [.camel: day], "with its first date")
        // What's missing turns up more often.
        let next = (0..<400).map { _ in a.next(in: .desert) }
        XCTAssertLessThan(next.filter { $0 == .camel }.count, 80); XCTAssertEqual(Set(next).count, 3)
    }

    /// Set KUDZU_JOURNAL to a path to get a picture of the journal.
    func testJournalPicture() throws {
        guard let path = ProcessInfo.processInfo.environment["KUDZU_JOURNAL"] else { throw XCTSkip("no KUDZU_JOURNAL") }
        let name = "app.kudzu.tests.picture", store = try XCTUnwrap(UserDefaults(suiteName: name)), journal = Journal(), settings = Settings(store: store)
        defer { store.removePersistentDomain(forName: name) }
        for (i, f) in [Find.toucan, .idol, .fox, .blueMushroom, .deer, .camel, .octopus].enumerated() { journal.add(f, on: Date(timeIntervalSince1970: 1_790_000_000 + Double(i) * 200_000)) }
        let window = JournalWindow(journal: journal, settings: settings)
        window.orderFrontRegardless()
        RunLoop.main.run(until: Date().addingTimeInterval(0.8))
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture"); p.arguments = ["-x", "-o", "-l\(window.windowNumber)", path]
        try p.run(); p.waitUntilExit(); window.orderOut(nil)
    }
}
