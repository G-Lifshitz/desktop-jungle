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

    private func file(_ name: String, _ type: UTType?, screenshot: Bool = false) -> DesktopFile {
        DesktopFile(name: name, type: type, isScreenshot: screenshot, lastTouched: Date(), daysIgnored: 0)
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

    // MARK: Opening files

    func testDoubleClickHitsIconOrLabel() {
        let frame = CGRect(x: 100, y: 100, width: 64, height: 64)
        let icons = [IconPlacement(kind: .file, name: "a", frame: frame),
                     IconPlacement(kind: .stack, name: "s", frame: frame.offsetBy(dx: 200, dy: 0))]
        func hit(_ x: CGFloat, _ y: CGFloat) -> String? {
            IconHitTest.file(at: CGPoint(x: x, y: y), placements: icons)
        }
        XCTAssertEqual(hit(130, 130), "a")
        XCTAssertEqual(hit(130, 180), "a", "label")
        XCTAssertNil(hit(130, 260))
        XCTAssertNil(hit(330, 130), "opening a stack isn't opening its files")
    }

    func testOpenedFilesAreRemembered() throws {
        let suite = "DesktopJungleTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let name = "missing.webloc"
        DesktopScanner(defaults: defaults).recordOpened(name)
        XCTAssertNotNil(defaults.dictionary(forKey: "openedAt")?[name] as? Date)
        // Dropped once a scan shows the file is gone.
        if DesktopScanner(defaults: defaults).scan() != nil {
            XCTAssertNil(defaults.dictionary(forKey: "openedAt")?[name])
        }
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

    func testOpenAtLoginNeedsTheApplicationsFolder() {
        let home = URL(fileURLWithPath: "/Users/me")
        func ok(_ path: String) -> Bool { LoginItem.isInstalled(URL(fileURLWithPath: path), home: home) }
        XCTAssertTrue(ok("/Applications/Desktop Jungle.app"))
        XCTAssertTrue(ok("/Applications/Fun/Desktop Jungle.app"))
        XCTAssertTrue(ok("/Users/me/Applications/Desktop Jungle.app"))
        XCTAssertFalse(ok("/Volumes/Desktop Jungle/Desktop Jungle.app"))
        XCTAssertFalse(ok("/Users/me/Downloads/Desktop Jungle.app"))
        XCTAssertFalse(ok("/private/var/folders/x/AppTranslocation/y/d/Desktop Jungle.app"))
    }
}
