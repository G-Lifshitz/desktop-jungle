import Foundation
import CoreServices
import UniformTypeIdentifiers

/// How overgrown a file is, based on how long it has been ignored.
enum Stage: Int, Comparable, CaseIterable {
    case fresh = 0, dust, moss, jungle

    static let dustAfter: TimeInterval = 7 * 86_400
    static let mossAfter: TimeInterval = 30 * 86_400
    static let jungleAfter: TimeInterval = 90 * 86_400

    init(idle: TimeInterval) {
        switch idle {
        case ..<Stage.dustAfter: self = .fresh
        case ..<Stage.mossAfter: self = .dust
        case ..<Stage.jungleAfter: self = .moss
        default: self = .jungle
        }
    }

    var label: String {
        switch self {
        case .fresh: return "fresh"
        case .dust: return "dust"
        case .moss: return "moss"
        case .jungle: return "jungle"
        }
    }

    static func < (a: Stage, b: Stage) -> Bool { a.rawValue < b.rawValue }
}

struct DesktopFile {
    let name: String
    let type: UTType?
    let isScreenshot: Bool
    let lastTouched: Date
    let stage: Stage
}

/// Reads ~/Desktop and works out how long each item has been ignored.
/// Read-only: never modifies anything.
final class DesktopScanner {
    let desktopURL = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask)[0]

    /// When true, stages are assigned from a stable hash of the file name so
    /// every stage shows up even on a tidy desktop.
    var demoAges = false

    /// When we saw each file being opened. macOS doesn't record this for web links
    /// and some other items. Kept in our preferences, not on the files.
    private var openedAt: [String: Date]
    private let defaults: UserDefaults
    private static let openedKey = "openedAt"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        openedAt = defaults.dictionary(forKey: Self.openedKey) as? [String: Date] ?? [:]
    }

    func recordOpened(_ name: String, at date: Date = Date()) {
        openedAt[name] = date
        defaults.set(openedAt, forKey: Self.openedKey)
    }

    private let keys: Set<URLResourceKey> = [
        .contentModificationDateKey, .addedToDirectoryDateKey, .creationDateKey, .contentTypeKey,
    ]

    /// nil if the folder can't be read, which must not look like "all files gone".
    func scan(now: Date = Date()) -> [String: DesktopFile]? {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: desktopURL, includingPropertiesForKeys: Array(keys), options: [.skipsHiddenFiles]
        ) else { return nil }

        var result: [String: DesktopFile] = [:]
        for url in urls {
            let name = url.lastPathComponent
            let values = try? url.resourceValues(forKeys: keys)
            let metadata = MDItemCreateWithURL(nil, url as CFURL)
            let touched = max(lastTouched(values, metadata), openedAt[name] ?? .distantPast)
            let stage = demoAges
                ? Stage(rawValue: Int(stableHash(name) % 4))!
                : Stage(idle: now.timeIntervalSince(touched))
            let isScreenshot = metadata.flatMap {
                MDItemCopyAttribute($0, "kMDItemIsScreenCapture" as CFString) as? Bool
            } ?? false
            result[name] = DesktopFile(
                name: name, type: values?.contentType, isScreenshot: isScreenshot,
                lastTouched: touched, stage: stage)
        }
        // Forget files that left, so a later file with the same name starts clean.
        if openedAt.keys.contains(where: { result[$0] == nil }) {
            openedAt = openedAt.filter { result[$0.key] != nil }
            defaults.set(openedAt, forKey: Self.openedKey)
        }
        return result
    }

    /// The most recent of: modified, added to the Desktop, last opened.
    /// Access time is ignored on purpose: Quick Look and Spotlight bump it.
    private func lastTouched(_ values: URLResourceValues?, _ metadata: MDItem?) -> Date {
        let used = metadata.flatMap { MDItemCopyAttribute($0, kMDItemLastUsedDate) as? Date }
        return [values?.contentModificationDate, values?.addedToDirectoryDate, values?.creationDate, used]
            .compactMap { $0 }.max() ?? Date()
    }

    private func stableHash(_ s: String) -> UInt32 {
        s.utf8.reduce(UInt32(5381)) { ($0 &<< 5) &+ $0 &+ UInt32($1) }
    }
}
