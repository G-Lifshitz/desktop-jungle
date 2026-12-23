import AppKit
import ServiceManagement

/// Opening at login, using macOS's own list (System Settings > General > Login Items).
enum LoginItem {
    static var isOn: Bool { SMAppService.mainApp.status == .enabled }

    /// macOS remembers where the app was, so it should be in its final place first,
    /// not in Downloads or on a disk image.
    static var isInstalled: Bool { isInstalled(Bundle.main.bundleURL) }

    static func isInstalled(_ app: URL, home: URL = FileManager.default.homeDirectoryForCurrentUser) -> Bool {
        let folder = app.deletingLastPathComponent().path
        return [ "/Applications", home.path + "/Applications" ].contains { folder == $0 || folder.hasPrefix($0 + "/") }
    }

    static func set(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            // Turned off by the user in System Settings: only they can turn it back on.
            if SMAppService.mainApp.status != .requiresApproval {
                NSApp.activate(ignoringOtherApps: true)
                NSAlert(error: error).runModal()
            }
        }
        if on, SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }
}
