import XCTest
@testable import Kudzu

final class DebugTextTests: XCTestCase {
    func testNoNamesUnlessAsked() {
        func file(_ name: String) -> DesktopFile { DesktopFile(name: name, type: nil, isScreenshot: false, lastTouched: Date(), daysIgnored: 9) }
        func place(_ kind: IconPlacement.Kind, _ name: String) -> IconPlacement { IconPlacement(kind: kind, name: name, frame: CGRect(x: 1, y: 2, width: 64, height: 64)) }
        let d = DebugText(source: "Accessibility", stacks: "Kind", notes: ["Scenery: jungle"], screens: [("Sam's display", CGRect(x: 0, y: 0, width: 100, height: 100), 2)],
                          icons: [(place(.file, "divorce.pdf"), [file("divorce.pdf")]), (place(.stack, "Private"), [file("a.txt"), file("b.txt")]), (place(.other, "Backup"), [])], unplaced: ["diary.txt"])
        let safe = DebugText.make(d, names: false), full = DebugText.make(d, names: true)
        for name in ["Sam", "divorce", "Private", "a.txt", "b.txt", "Backup", "diary"] {
            XCTAssertFalse(safe.contains(name), name); XCTAssertTrue(full.contains(name), name)
        }
        for part in ["display 1", "file 4", "stack 1", "other 1", "=9d", "(1.0, 2.0, 64.0, 64.0)"] { XCTAssertTrue(safe.contains(part), part) }
    }
}
