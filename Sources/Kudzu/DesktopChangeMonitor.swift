import AppKit
import ApplicationServices

/// Says when the desktop may have changed, so nothing has to poll quickly.
///
/// Finder never sends "moved" notifications for desktop icons, so this combines
/// the signals that do exist: desktop selection changes, mouse releases while
/// Finder is active (drags, menus, double-clicks), folder writes and disks
/// coming and going. A slow timer catches what's left, such as Finder keyboard
/// shortcuts and files that simply got older.
final class DesktopChangeMonitor {
    private let folder: URL
    private let locator: AccessibilityLocator
    private let onChange: () -> Void
    /// Called with the global, top-left origin point of a double-click on the desktop.
    private let onDoubleClick: (CGPoint) -> Void

    private var folderSource: DispatchSourceFileSystemObject?
    private var mouseMonitor: Any?
    private var doubleClickMonitor: Any?
    private var workspaceTokens: [NSObjectProtocol] = []
    private var systemTokens: [NSObjectProtocol] = []
    private var timer: Timer?
    private var observer: AXObserver?
    private var pending: [DispatchWorkItem] = []

    init(folder: URL, locator: AccessibilityLocator, onChange: @escaping () -> Void,
         onDoubleClick: @escaping (CGPoint) -> Void) {
        self.folder = folder
        self.locator = locator
        self.onChange = onChange
        self.onDoubleClick = onDoubleClick
    }

    deinit { stop() }

    func start() {
        stop()
        watchFolder()
        attachObserver()

        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseUp) { [weak self] _ in
            if Self.finderIsActive { self?.changed() }
        }

        // On press, not release: by then the opened window may cover the icon.
        doubleClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
            guard event.clickCount == 2, let mainScreen = NSScreen.screens.first else { return }
            let p = event.locationInWindow  // screen coordinates for global events
            guard IconHitTest.reachesDesktop(p) else { return }
            self?.onDoubleClick(CGPoint(x: p.x, y: mainScreen.frame.height - p.y))
        }

        let center = NSWorkspace.shared.notificationCenter
        let names = [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification, NSWorkspace.didWakeNotification]
        workspaceTokens = names.map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.changed() }
        }
        workspaceTokens.append(center.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            guard app?.bundleIdentifier == "com.apple.finder" else { return }
            self?.observer = nil  // belonged to the old Finder process
            self?.changed()
        })
        // Accessibility permissions changed, or the screen was unlocked (Finder
        // reports no icons while it's locked).
        systemTokens = ["com.apple.accessibility.api", "com.apple.screenIsUnlocked"].map { name in
            DistributedNotificationCenter.default().addObserver(
                forName: Notification.Name(name), object: nil, queue: .main
            ) { [weak self] _ in self?.changed() }
        }

        let timer = Timer(timeInterval: 30, repeats: true) { [weak self] _ in self?.fire() }
        timer.tolerance = 10
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        fire()
    }

    func stop() {
        pending.forEach { $0.cancel() }; pending = []
        folderSource?.cancel(); folderSource = nil
        if let mouseMonitor { NSEvent.removeMonitor(mouseMonitor) }
        mouseMonitor = nil
        if let doubleClickMonitor { NSEvent.removeMonitor(doubleClickMonitor) }
        doubleClickMonitor = nil
        workspaceTokens.forEach(NSWorkspace.shared.notificationCenter.removeObserver)
        workspaceTokens = []
        systemTokens.forEach(DistributedNotificationCenter.default().removeObserver)
        systemTokens = []
        timer?.invalidate(); timer = nil
        detachObserver()
    }

    private static var finderIsActive: Bool {
        NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.apple.finder"
    }

    /// Checks a few times: soon, after Finder's animations, and once Spotlight has
    /// had time to record that a file was opened. Bursts collapse into one set.
    private func changed() {
        pending.forEach { $0.cancel() }
        pending = [0.2, 1.0, 4.0].map { delay in
            let work = DispatchWorkItem { [weak self] in self?.fire() }
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
            return work
        }
    }

    private func fire() {
        if observer == nil { attachObserver() }
        onChange()
    }

    private func watchFolder() {
        let fd = open(folder.path, O_EVTONLY)
        guard fd >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: .write, queue: .main)
        source.setEventHandler { [weak self] in self?.changed() }
        source.setCancelHandler { close(fd) }
        source.resume()
        folderSource = source
    }

    private func attachObserver() {
        guard observer == nil, let elements = try? locator.observableElements(), let first = elements.first else { return }
        var pid: pid_t = 0
        var created: AXObserver?
        let callback: AXObserverCallback = { _, _, _, context in
            guard let context else { return }
            Unmanaged<DesktopChangeMonitor>.fromOpaque(context).takeUnretainedValue().changed()
        }
        guard AXUIElementGetPid(first, &pid) == .success,
              AXObserverCreate(pid, callback, &created) == .success, let created else { return }
        let context = Unmanaged.passUnretained(self).toOpaque()
        let added = elements.map {
            AXObserverAddNotification(created, $0, kAXSelectedChildrenChangedNotification as CFString, context)
        }
        guard added.contains(.success) else { return }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(created), .commonModes)
        observer = created
    }

    private func detachObserver() {
        guard let observer else { return }
        CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        self.observer = nil
    }
}
