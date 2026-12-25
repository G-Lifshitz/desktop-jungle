import CoreGraphics
import Foundation

/// What the app knows about the desktop, for working out why something is in the wrong place.
struct DebugText {
    let source: String, stacks: String?, notes: [String]
    let screens: [(name: String, frame: CGRect, scale: Double)]
    let icons: [(place: IconPlacement, files: [DesktopFile])]
    let unplaced: [String]

    /// Without `names`, everything the user may have named gets a number instead.
    static func make(_ d: DebugText, names: Bool) -> String {
        var numbers: [String: Int] = [:]
        func call(_ name: String, _ kind: String) -> String {
            if names { return name }
            let key = "\(kind)/\(name)", n = numbers[key] ?? numbers.keys.filter { $0.hasPrefix(kind + "/") }.count + 1
            numbers[key] = n
            return "\(kind) \(n)"
        }
        var lines = ["Source: \(d.source)", "Stacks grouped by: \(d.stacks ?? "off")"] + d.notes
        for s in d.screens { lines.append("\(call(s.name, "display")): frame=\(s.frame) scale=\(s.scale)") }
        lines.append("Icons (global top-left coords):")
        for (p, files) in d.icons.sorted(by: { $0.place.name < $1.place.name }) {
            let inside = files.sorted { $0.name < $1.name }.map { "\(call($0.name, "file"))=\($0.daysIgnored)d" }
            lines.append("  \(p.kind) \(call(p.name, "\(p.kind)")): \(p.frame) [\(inside.joined(separator: ", "))]")
        }
        if !d.unplaced.isEmpty { lines.append("Not placed: \(d.unplaced.map { call($0, "file") }.joined(separator: ", "))") }
        return lines.joined(separator: "\n") + "\n"
    }
}
