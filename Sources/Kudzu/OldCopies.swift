import AppKit

/// Version 0.1.0 was called Desktop Jungle, so installing Kudzu doesn't replace it.
enum OldCopies {
    private static let keep = "keepsOldCopy"

    /// Only one copy should draw on the desktop: the one opened last.
    static func quitOthers() {
        guard let id = Bundle.main.bundleIdentifier else { return }
        for app in NSRunningApplication.runningApplications(withBundleIdentifier: id) where app != .current { app.terminate() }
    }

    /// Asks once whether to put the old app in the Trash.
    static func offerToRemove(store: UserDefaults = .standard) {
        guard !store.bool(forKey: keep), LoginItem.isInstalled, let id = Bundle.main.bundleIdentifier,
              let old = find(id, in: Bundle.main.bundleURL.deletingLastPathComponent()) else { return }
        let alert = NSAlert()
        alert.messageText = "Desktop Jungle is now Kudzu"
        alert.informativeText = "The old app is still in your Applications folder. Your settings and plants are already in Kudzu."
        alert.addButton(withTitle: "Move Old App to Trash"); alert.addButton(withTitle: "Keep It")
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return store.set(true, forKey: keep) }
        do { try FileManager.default.trashItem(at: old, resultingItemURL: nil) } catch { NSAlert(error: error).runModal(); return }
        // macOS may still have the old one down as what to open at login.
        if LoginItem.isOn { LoginItem.set(false); LoginItem.set(true) }
    }

    /// The old app, if it's really ours.
    static func find(_ id: String, in folder: URL) -> URL? {
        let app = folder.appendingPathComponent("Desktop Jungle.app")
        let info = NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist"))
        return info?["CFBundleIdentifier"] as? String == id ? app : nil
    }
}
