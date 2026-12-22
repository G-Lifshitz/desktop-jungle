import AppKit
import ApplicationServices

/// Menu bar app that marks neglected desktop files by stage. Still draws plain
/// coloured squares; the plants come next.
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var windows: [OverlayWindow] = []

    private let scanner = DesktopScanner()
    private let finderLocator = FinderScriptLocator()
    private lazy var axLocator = AccessibilityLocator(desktopURL: scanner.desktopURL)
    private lazy var monitor = DesktopChangeMonitor(
        folder: scanner.desktopURL, locator: axLocator,
        onChange: { [weak self] in self?.refresh() },
        onDoubleClick: { [weak self] in self?.doubleClicked(at: $0) })
    private let stackGrouping = StackGrouping.fromSystem()
    private let locateQueue = DispatchQueue(label: "desktopjungle.locate")
    private var locating = false
    private var refreshAgain = false

    private var enabled = true
    private var showAnchors = false

    private var files: [String: DesktopFile] = [:]
    private var placements: [IconPlacement] = []
    private var stackMembers: [String: [DesktopFile]] = [:]
    private var stacksGroupedBy: String?
    /// Last known stage+frame of every placed file, for detecting blooms.
    private var lastSeen: [String: (stage: Stage, frame: CGRect)] = [:]
    private var blooms: [(frame: CGRect, until: Date)] = []

    private var activeSource = "none"
    private var lastError: Error?
    private var lastLocateMs: Double = 0

    /// `--debug` prints the state to stdout whenever it changes.
    private let printsState = CommandLine.arguments.contains("--debug")
    private var lastPrinted = ""

    // MARK: Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "🌿"
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        rebuildWindows()

        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)

        if !AXIsProcessTrusted() { requestAccessibility() }
        monitor.start()
    }

    @objc private func screensChanged() {
        rebuildWindows()
        render()
        refresh()
    }

    private func rebuildWindows() {
        windows.forEach { $0.orderOut(nil) }
        windows = NSScreen.screens.map { OverlayWindow(screen: $0) }
        for w in windows {
            w.overlayView.showAnchors = showAnchors
            if enabled { w.orderFrontRegardless() }
        }
    }

    // MARK: Data

    private func refresh() {
        guard enabled else { return }
        // Don't drop a change that arrives while a check is running.
        guard !locating else { refreshAgain = true; return }

        let newFiles = scanner.scan()
        stacksGroupedBy = desktopStackGrouping()

        let locator: IconLocator
        if AXIsProcessTrusted() {
            locator = axLocator
        } else if stacksGroupedBy == nil {
            locator = finderLocator
        } else {
            // The Finder script's positions are wrong while Stacks are on, so
            // draw nothing rather than plants in the wrong places.
            activeSource = "none"
            apply(files: newFiles, placements: [], error: LocatorError.notTrusted)
            return
        }

        activeSource = locator.title
        locating = true
        locateQueue.async { [weak self] in
            let start = CFAbsoluteTimeGetCurrent()
            let result = Result { try locator.locate() }
            let ms = (CFAbsoluteTimeGetCurrent() - start) * 1000
            DispatchQueue.main.async {
                guard let self else { return }
                self.locating = false
                self.lastLocateMs = ms
                switch result {
                case .success(let p): self.apply(files: newFiles, placements: p, error: nil)
                case .failure(let e): self.apply(files: newFiles, placements: [], error: e)
                }
                if self.refreshAgain { self.refreshAgain = false; self.refresh() }
            }
        }
    }

    private func doubleClicked(at point: CGPoint) {
        guard let name = IconHitTest.file(at: point, placements: placements), files[name] != nil else { return }
        scanner.recordOpened(name)
        refresh()
    }

    private func apply(files newFiles: [String: DesktopFile]?, placements newPlacements: [IconPlacement], error: Error?) {
        if let newFiles {
            detectBlooms(newFiles: newFiles)
            files = newFiles
        }
        placements = newPlacements
        lastError = error

        let placed = Set(placements.filter { $0.kind == .file }.map(\.name))
        stackMembers = stackGrouping.assign(
            files.values.filter { !placed.contains($0.name) },
            toStacks: placements.filter { $0.kind == .stack }.map(\.name),
            groupedBy: stacksGroupedBy)
        for p in placements {
            for file in members(of: p) { lastSeen[file.name] = (file.stage, p.frame) }
        }
        render()
        printState()
    }

    /// The files an icon stands for: one, or everything inside a collapsed stack.
    private func members(of p: IconPlacement) -> [DesktopFile] {
        switch p.kind {
        case .file: return files[p.name].map { [$0] } ?? []
        case .stack: return stackMembers[p.name] ?? []
        case .other: return []
        }
    }

    /// Desktop files we have no icon for and couldn't assign to a stack.
    private var unplacedFiles: [String] {
        let placed = Set(placements.flatMap(members(of:)).map(\.name))
        return files.keys.filter { !placed.contains($0) }.sorted()
    }

    /// A file that was overgrown and is now gone, or freshly touched, blooms.
    private func detectBlooms(newFiles: [String: DesktopFile]) {
        let handled = lastSeen.filter { name, _ in newFiles[name].map { $0.stage == .fresh } ?? true }
        for name in handled.keys { lastSeen[name] = nil }
        bloom(handled.values.filter { $0.stage > .fresh }.map(\.frame))
    }

    private func bloom(_ frames: [CGRect]) {
        guard !frames.isEmpty else { return }
        let until = Date().addingTimeInterval(1.5)
        blooms += frames.map { ($0, until) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { [weak self] in self?.render() }
    }

    // MARK: Rendering

    private func render() {
        let now = Date()
        blooms.removeAll { $0.until < now }
        let someFilesUnplaced = !unplacedFiles.isEmpty

        var items: [OverlayItem] = placements.compactMap { p in
            // A stack looks as bad as the most neglected file inside it.
            let stage = members(of: p).map(\.stage).max()
            // Disks get nothing, and neither does an expanded (empty) stack.
            if stage == nil && !(p.kind == .stack && someFilesUnplaced) { return nil }
            return OverlayItem(frame: p.frame, anchor: p.anchor, stage: stage)
        }
        items += blooms.map { OverlayItem(frame: $0.frame, anchor: nil, stage: nil, blooming: true) }
        for w in windows { w.overlayView.items = enabled ? items : [] }
    }

    private var status: String {
        if let lastError {
            let hint = stacksGroupedBy != nil && !AXIsProcessTrusted() ? " (needed while Stacks are on)" : ""
            return "⚠️ \(lastError.localizedDescription)\(hint)"
        }
        let missing = unplacedFiles.count
        return "\(files.count) files" + (missing > 0 ? " · \(missing) not placed" : "")
            + String(format: " · %@ · %.0f ms", activeSource, lastLocateMs)
    }

    // MARK: Menu

    /// Built only when opened, so background refreshes don't touch it.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let statusLine = NSMenuItem(title: status, action: nil, keyEquivalent: "")
        statusLine.isEnabled = false
        menu.addItem(statusLine)
        if !AXIsProcessTrusted() {
            menu.addItem(item("Grant Accessibility…", #selector(requestAccessibility)))
        }
        menu.addItem(.separator())
        menu.addItem(item("Show Jungle", #selector(toggleEnabled), state: enabled))
        menu.addItem(.separator())
        menu.addItem(item("Demo ages (fake stages)", #selector(toggleDemo), state: scanner.demoAges))
        menu.addItem(item("Show anchor crosshairs", #selector(toggleAnchors), state: showAnchors))
        menu.addItem(item("Simulate bloom", #selector(simulateBloom)))
        menu.addItem(item("Refresh now", #selector(refreshNow), key: "r"))
        menu.addItem(item("Copy debug info", #selector(copyDebug)))
        menu.addItem(.separator())
        menu.addItem(item("Quit Desktop Jungle", #selector(quit), key: "q"))
    }

    private func item(_ title: String, _ action: Selector, state: Bool? = nil, key: String = "") -> NSMenuItem {
        let mi = NSMenuItem(title: title, action: action, keyEquivalent: key)
        mi.target = self
        if let state { mi.state = state ? .on : .off }
        return mi
    }

    @objc private func toggleEnabled() {
        enabled.toggle()
        if enabled {
            // Whatever happened while hidden shouldn't bloom now.
            lastSeen = [:]
            windows.forEach { $0.orderFrontRegardless() }
            monitor.start()
        } else {
            monitor.stop()
            windows.forEach { $0.orderOut(nil) }
        }
        render()
    }

    @objc private func requestAccessibility() {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opts)
    }

    @objc private func toggleDemo() {
        scanner.demoAges.toggle()
        lastSeen = [:]
        refresh()
    }

    @objc private func toggleAnchors() {
        showAnchors.toggle()
        for w in windows {
            w.overlayView.showAnchors = showAnchors
            w.overlayView.needsDisplay = true
        }
    }

    @objc private func simulateBloom() {
        bloom(placements.filter { members(of: $0).contains { $0.stage > .fresh } }.map(\.frame))
        render()
    }

    @objc private func refreshNow() { refresh() }

    /// Everything needed to diagnose misalignment, ready to paste.
    @objc private func copyDebug() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString("Status: \(status)\n" + debugText(), forType: .string)
    }

    private func printState() {
        guard printsState else { return }
        let text = debugText()
        guard text != lastPrinted else { return }
        lastPrinted = text
        print("[\(Date())]\n\(text)")
        fflush(stdout)
    }

    private func debugText() -> String {
        var lines = ["Source: \(activeSource)", "Stacks grouped by: \(stacksGroupedBy ?? "off")"]
        if let lastError { lines.append("Error: \(lastError.localizedDescription)") }
        for s in NSScreen.screens {
            lines.append("Screen \(s.localizedName): frame=\(s.frame) scale=\(s.backingScaleFactor)")
        }
        lines.append("Icons (global top-left coords):")
        for p in placements.sorted(by: { $0.name < $1.name }) {
            let inside = members(of: p).sorted { $0.name < $1.name }.map { "\($0.name)=\($0.stage.label)" }
            lines.append("  \(p.kind) \(p.name): \(p.frame) [\(inside.joined(separator: ", "))]")
        }
        if !unplacedFiles.isEmpty { lines.append("Not placed: \(unplacedFiles.joined(separator: ", "))") }
        return lines.joined(separator: "\n") + "\n"
    }

    @objc private func quit() { NSApp.terminate(nil) }
}
