import UniformTypeIdentifiers
import XCTest
@testable import DesktopJungle

final class DesktopJungleTests: XCTestCase {
    private let day: TimeInterval = 86_400

    func testStageBoundaries() {
        XCTAssertEqual(Stage(idle: 0), .fresh)
        XCTAssertEqual(Stage(idle: 7 * day - 1), .fresh)
        XCTAssertEqual(Stage(idle: 7 * day), .dust)
        XCTAssertEqual(Stage(idle: 30 * day), .moss)
        XCTAssertEqual(Stage(idle: 90 * day), .jungle)
    }

    // MARK: Stacks

    private func file(_ name: String, _ type: UTType?, screenshot: Bool = false, _ stage: Stage = .fresh) -> DesktopFile {
        DesktopFile(name: name, type: type, isScreenshot: screenshot, lastTouched: Date(), stage: stage)
    }

    private func names(_ result: [String: [DesktopFile]]) -> [String: [String]] {
        result.mapValues { $0.map(\.name).sorted() }
    }

    func testFilesGoToTheMatchingStack() {
        let grouping = StackGrouping.fromSystem(languages: ["en"])
        let files = [file("a.txt", .plainText), file("b.png", .png), file("c.pdf", .pdf), file("shot.png", .png, screenshot: true)]
        let result = grouping.assign(
            files, toStacks: ["Documents", "Images", "PDF Documents", "Screenshots"], groupedBy: "Kind")
        XCTAssertEqual(names(result), [
            "Documents": ["a.txt"], "Images": ["b.png"], "PDF Documents": ["c.pdf"], "Screenshots": ["shot.png"],
        ])
    }

    /// Where Finder really put these on macOS 26 (two empty files of each kind).
    func testMatchesObservedFinderStacks() throws {
        let observed = [
            "Developer": ["swift", "html", "sh"], "Documents": ["txt", "md", "csv", "rtf", "docx"],
            "Images": ["png"], "PDF Documents": ["pdf"], "Movies": ["mov"], "Music": ["mp3"],
            "Spreadsheets": ["xlsx"], "Presentations": ["pptx"], "Other": ["json", "zip", "webloc"],
        ]
        let grouping = StackGrouping.fromSystem(languages: ["en"])
        for (stack, extensions) in observed {
            for ext in extensions {
                let f = file("x.\(ext)", try XCTUnwrap(UTType(filenameExtension: ext)))
                XCTAssertEqual(names(grouping.assign([f], toStacks: Array(observed.keys), groupedBy: "Kind")),
                               [stack: [f.name]], ext)
            }
        }
    }

    func testStackNamesAreLocalized() {
        let grouping = StackGrouping.fromSystem(languages: ["de-CH"])
        let result = grouping.assign(
            [file("a.txt", .plainText), file("b.png", .png)], toStacks: ["Dokumente", "Bilder"], groupedBy: "Kind")
        XCTAssertEqual(names(result), ["Dokumente": ["a.txt"], "Bilder": ["b.png"]])
    }

    func testSingleStackTakesEverythingWhateverTheGrouping() {
        let grouping = StackGrouping(rules: [], titles: [:])
        let files = [file("a", nil), file("b.png", .png)]
        XCTAssertEqual(names(grouping.assign(files, toStacks: ["Today"], groupedBy: "Date Added")), ["Today": ["a", "b.png"]])
    }

    func testSeveralDateStacksAreNotGuessed() {
        let grouping = StackGrouping.fromSystem(languages: ["en"])
        XCTAssertTrue(grouping.assign([file("b.png", .png)], toStacks: ["Today", "Images"], groupedBy: "Date Added").isEmpty)
    }

    // MARK: Telling files, stacks and disks apart

    func testIdentifyByURL() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("Webmail.webloc")
        try Data().write(to: url)
        let reference = try XCTUnwrap((url as NSURL).fileReferenceURL())

        let locator = AccessibilityLocator(desktopURL: folder)
        XCTAssertTrue(locator.identify(url: reference, title: "Webmail") == (.file, "Webmail.webloc"))
        XCTAssertTrue(locator.identify(url: nil, title: "Documents") == (.stack, "Documents"))
        XCTAssertTrue(locator.identify(url: URL(fileURLWithPath: "/"), title: "Macintosh HD") == (.other, "Macintosh HD"))
    }
}
