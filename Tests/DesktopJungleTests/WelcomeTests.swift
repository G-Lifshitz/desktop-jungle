import AppKit
import XCTest
@testable import DesktopJungle

final class WelcomeTests: XCTestCase {
    private func wait(_ done: () -> Bool) {
        let limit = Date().addingTimeInterval(5)
        while !done(), Date() < limit { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
    }

    func testDesktopAccessIsReported() {
        var changes = 0
        func model(_ path: String) -> WelcomeModel {
            WelcomeModel(folder: URL(fileURLWithPath: path), onAccessChange: { changes += 1 }, onPreview: { _ in })
        }
        let good = model(NSTemporaryDirectory())
        good.askForDesktop(); wait { good.desktop == .granted }
        XCTAssertEqual(good.desktop, .granted)
        XCTAssertGreaterThan(changes, 0)

        changes = 0
        let bad = model("/nonexistent")
        bad.askForDesktop(); wait { bad.desktop == .denied }
        XCTAssertEqual(bad.desktop, .denied)
        XCTAssertEqual(changes, 0)
    }

    func testClosingTheWindowFinishesSetup() {
        var closed = 0
        let model = WelcomeModel(folder: URL(fileURLWithPath: NSTemporaryDirectory()), onAccessChange: {}, onPreview: { _ in })
        let window = WelcomeWindow(model: model) { closed += 1 }
        XCTAssertGreaterThan(window.frame.height, 400)
        window.close()
        XCTAssertEqual(closed, 1)
    }

    /// Set JUNGLE_WELCOME to a path to get a picture of the welcome window.
    func testWelcomePicture() throws {
        guard let path = ProcessInfo.processInfo.environment["JUNGLE_WELCOME"] else { throw XCTSkip("no JUNGLE_WELCOME") }
        let env = ProcessInfo.processInfo.environment, ready = env["JUNGLE_WELCOME_NEW"] == nil
        NSApplication.shared.applicationIconImage = NSImage(contentsOfFile: "Resources/AppIcon.icns")
        let model = WelcomeModel(folder: URL(fileURLWithPath: NSTemporaryDirectory()), isTrusted: { ready }, onAccessChange: {}, onPreview: { _ in })
        let window = WelcomeWindow(model: model) {}
        window.appearance = NSAppearance(named: ready ? .darkAqua : .aqua)
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        let view = try XCTUnwrap(window.contentView)
        XCTAssertEqual(view.frame.height, view.fittingSize.height, accuracy: 1)
        let rep = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.effectiveAppearance.performAsCurrentDrawingAppearance {
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
            NSColor.windowBackgroundColor.setFill()
            view.bounds.fill()
        }
        view.cacheDisplay(in: view.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    }

    func testPermissionGivenWhileOpenIsNoticed() {
        var trusted = false, changes = 0
        let model = WelcomeModel(folder: URL(fileURLWithPath: NSTemporaryDirectory()), isTrusted: { trusted },
                                 onAccessChange: { changes += 1 }, onPreview: { _ in })
        XCTAssertEqual(model.desktop, .unknown)
        trusted = true; model.check()
        XCTAssertTrue(model.accessibility)
        XCTAssertEqual(changes, 0, "must not read the desktop before its button is clicked")
        model.askForDesktop(); wait { model.ready }
        XCTAssertTrue(model.ready)
        XCTAssertEqual(changes, 1)
    }
}
