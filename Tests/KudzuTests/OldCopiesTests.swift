import XCTest
@testable import Kudzu

final class OldCopiesTests: XCTestCase {
    func testOnlyOurOwnOldAppIsFound() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString), inside = folder.appendingPathComponent("Desktop Jungle.app/Contents")
        defer { try? FileManager.default.removeItem(at: folder) }
        XCTAssertNil(OldCopies.find("a.b", in: folder))
        try FileManager.default.createDirectory(at: inside, withIntermediateDirectories: true)
        XCTAssertNil(OldCopies.find("a.b", in: folder))
        XCTAssertTrue(NSDictionary(dictionary: ["CFBundleIdentifier": "a.b"]).write(to: inside.appendingPathComponent("Info.plist"), atomically: true))
        XCTAssertNil(OldCopies.find("a.c", in: folder), "somebody else's")
        XCTAssertEqual(OldCopies.find("a.b", in: folder)?.lastPathComponent, "Desktop Jungle.app")
    }
}
