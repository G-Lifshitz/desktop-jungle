import AppKit
import ApplicationServices

/// Where one desktop icon is on screen.
/// All coordinates are global, top-left origin (the main display's top-left
/// is 0,0, y grows downward), which is what both Finder and Accessibility use.
struct IconPlacement: Equatable {
    enum Kind: Equatable {
        /// Something in the Desktop folder; `name` is its full file name.
        case file
        /// A collapsed or expanded Desktop Stack; `name` is the stack's title.
        case stack
        /// A disk, server or anything else that isn't a Desktop file.
        case other
    }

    let kind: Kind
    let name: String
    let frame: CGRect

    /// A stack and a folder can have the same name.
    var id: String { "\(kind)/\(name)" }
}

enum LocatorError: LocalizedError {
    case notTrusted
    case finderNotRunning
    case noDesktop

    var errorDescription: String? {
        switch self {
        case .notTrusted: return "Accessibility permission not granted"
        case .finderNotRunning: return "Finder is not running"
        case .noDesktop: return "Couldn't find Finder's desktop in Accessibility"
        }
    }
}

/// How Finder's "Use Stacks" groups the desktop ("Kind", "Date Added"…), or nil
/// when Stacks are off.
func desktopStackGrouping() -> String? {
    let app = "com.apple.finder" as CFString
    CFPreferencesAppSynchronize(app)
    guard let settings = CFPreferencesCopyAppValue("DesktopViewSettings" as CFString, app) as? [String: Any],
          let groupBy = settings["GroupBy"] as? String, groupBy != "None" else { return nil }
    return groupBy
}

// MARK: - Accessibility (Finder's desktop AXImage elements)

/// Reads the real on-screen frames of the desktop icons from Finder's
/// accessibility tree. Needs Accessibility permission, but gives exact frames,
/// each icon's file URL, and Desktop Stacks.
final class AccessibilityLocator {
    let title = "Accessibility"
    private let desktopPath: String

    init(desktopURL: URL) {
        desktopPath = desktopURL.resolvingSymlinksInPath().path
    }

    /// Called on a background queue.
    func locate() throws -> [IconPlacement] {
        var result: [IconPlacement] = []
        for desktop in try desktopAreas() { collect(desktop, depth: 0, into: &result) }
        return result
    }

    /// The elements whose notifications tell us the desktop changed. Finder only
    /// accepts observers on the group inside the scroll area, not the area.
    func observableElements() throws -> [AXUIElement] {
        try desktopAreas().flatMap(children(of:))
            .filter { string(of: $0, kAXRoleAttribute) == kAXGroupRole }
    }

    private func desktopAreas() throws -> [AXUIElement] {
        guard AXIsProcessTrusted() else { throw LocatorError.notTrusted }
        guard let finder = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first else {
            throw LocatorError.finderNotRunning
        }
        let app = AXUIElementCreateApplication(finder.processIdentifier)
        AXUIElementSetMessagingTimeout(app, 1.0)
        // The desktop is a top-level AXScrollArea of the Finder app; ordinary
        // Finder windows are AXWindows, so they're skipped.
        let areas = children(of: app).filter { string(of: $0, kAXRoleAttribute) == kAXScrollAreaRole }
        guard !areas.isEmpty else { throw LocatorError.noDesktop }
        return areas
    }

    private func collect(_ el: AXUIElement, depth: Int, into out: inout [IconPlacement]) {
        if string(of: el, kAXRoleAttribute) == kAXImageRole,
           let title = string(of: el, kAXTitleAttribute), !title.isEmpty,
           let origin = point(of: el), let size = size(of: el) {
            let (kind, name) = identify(url: url(of: el), title: title)
            out.append(IconPlacement(kind: kind, name: name, frame: CGRect(origin: origin, size: size)))
            return
        }
        guard depth < 5 else { return }
        for child in children(of: el) { collect(child, depth: depth + 1, into: &out) }
    }

    /// Titles can hide extensions and a stack can share a folder's name, so go by
    /// the URL. Stacks are the only icons without one.
    func identify(url: URL?, title: String) -> (IconPlacement.Kind, String) {
        guard let url else { return (.stack, title) }
        // Finder hands out file reference URLs (file:///.file/id=…).
        guard let real = (url as NSURL).filePathURL else { return (.other, title) }
        let parent = real.deletingLastPathComponent().resolvingSymlinksInPath().path
        return parent == desktopPath ? (.file, real.lastPathComponent) : (.other, title)
    }

    private func url(of el: AXUIElement) -> URL? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(el, kAXURLAttribute as CFString, &value) == .success else { return nil }
        return value as? URL
    }

    private func children(of el: AXUIElement) -> [AXUIElement] {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(el, kAXChildrenAttribute as CFString, &value) == .success else { return [] }
        return (value as? [AXUIElement]) ?? []
    }

    private func string(of el: AXUIElement, _ attr: String) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(el, attr as CFString, &value) == .success else { return nil }
        return value as? String
    }

    private func point(of el: AXUIElement) -> CGPoint? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(el, kAXPositionAttribute as CFString, &value) == .success,
              let v = value, CFGetTypeID(v) == AXValueGetTypeID() else { return nil }
        var p = CGPoint.zero
        return AXValueGetValue(v as! AXValue, .cgPoint, &p) ? p : nil
    }

    private func size(of el: AXUIElement) -> CGSize? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(el, kAXSizeAttribute as CFString, &value) == .success,
              let v = value, CFGetTypeID(v) == AXValueGetTypeID() else { return nil }
        var s = CGSize.zero
        return AXValueGetValue(v as! AXValue, .cgSize, &s) ? s : nil
    }
}
