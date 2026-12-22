import Foundation
import UniformTypeIdentifiers

/// Works out which files are inside which Desktop Stack. Finder doesn't say, so
/// this reuses macOS's own kind rules and translated stack names.
struct StackGrouping {
    /// Finder's kind rules, most specific type first.
    private let rules: [(type: UTType, group: String)]
    /// Group key ("IMAGES") to the title Finder shows ("Images", "Bilder"…).
    private let titles: [String: String]

    init(rules: [(type: UTType, group: String)], titles: [String: String]) {
        // Subtypes before supertypes: source code is also plain text. Counting
        // supertypes gives an order that is consistent for sorting.
        self.rules = rules.sorted { $0.type.supertypes.count > $1.type.supertypes.count }
        self.titles = titles
    }

    /// Loads the rules and names macOS ships. If Apple moves them, the result is
    /// empty and only the single-stack case still works.
    static func fromSystem(languages: [String] = Locale.preferredLanguages) -> StackGrouping {
        let finder = Bundle(path: "/System/Library/CoreServices/Finder.app")
        let metadata = Bundle(path: "/System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/Metadata.framework")

        let flat = finder?.url(forResource: "GroupByKind", withExtension: "plist")
            .flatMap { NSArray(contentsOf: $0) as? [String] } ?? []
        var rules: [(type: UTType, group: String)] = stride(from: 0, to: flat.count - 1, by: 2).compactMap { i in
            UTType(flat[i]).map { ($0, flat[i + 1]) }
        }
        // Missing from Finder's list, which only names older Excel and Numbers types.
        rules.append((.spreadsheet, "SPREADSHEETS"))

        var titles = strings("GroupNames", in: metadata, languages: languages)
        titles["SCREENSHOTS"] = strings("LocalizableMerged", in: finder, languages: languages)["GV13"]
        return StackGrouping(rules: rules, titles: titles)
    }

    private static func strings(_ table: String, in bundle: Bundle?, languages: [String]) -> [String: String] {
        guard let bundle else { return [:] }
        let best = Bundle.preferredLocalizations(from: bundle.localizations, forPreferences: languages)
        // English first, so a regional table only overrides what it defines.
        return (["en"] + best.reversed()).reduce(into: [:]) { result, language in
            guard let url = bundle.url(forResource: table, withExtension: "strings", subdirectory: nil, localization: language),
                  let strings = NSDictionary(contentsOf: url) as? [String: String] else { return }
            result.merge(strings) { $1 }
        }
    }

    /// Stack titles this file could be under, best guess first.
    func candidateTitles(type: UTType?, isScreenshot: Bool) -> [String] {
        var groups = isScreenshot ? ["SCREENSHOTS"] : []
        if let type {
            groups += rules.filter { type.conforms(to: $0.type) }
                .map { $0.group == "TEXT" ? "DOCUMENTS" : $0.group }  // the desktop has no Text stack
            // Word files and the like, unless a rule above already fits.
            if type.conforms(to: .compositeContent) { groups.append("DOCUMENTS") }
        }
        return (groups + ["OTHER"]).compactMap { titles[$0] }
    }

    /// Splits the files that have no icon of their own over the stacks on screen.
    /// Files that can't be placed with confidence are left out.
    func assign(_ files: [DesktopFile], toStacks stacks: [String], groupedBy grouping: String?) -> [String: [DesktopFile]] {
        if stacks.count == 1 { return files.isEmpty ? [:] : [stacks[0]: files] }
        guard grouping == "Kind" else { return [:] }
        let known = Set(stacks)
        var result: [String: [DesktopFile]] = [:]
        for file in files {
            let candidates = candidateTitles(type: file.type, isScreenshot: file.isScreenshot)
            if let title = candidates.first(where: known.contains) { result[title, default: []].append(file) }
        }
        return result
    }
}
