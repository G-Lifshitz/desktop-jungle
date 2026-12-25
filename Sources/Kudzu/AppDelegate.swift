import AppKit
import ApplicationServices

/// Menu bar app that lets neglected desktop files get overgrown.
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var windows: [OverlayWindow] = []

    private let scanner = DesktopScanner()
    private lazy var axLocator = AccessibilityLocator(desktopURL: scanner.desktopURL)
    private lazy var monitor = DesktopChangeMonitor(
        folder: scanner.desktopURL, locator: axLocator,
        onChange: { [weak self] in self?.refresh() },
        onDoubleClick: { [weak self] in self?.doubleClicked(at: $0) })
    private let stackGrouping = StackGrouping.fromSystem()
    private let locateQueue = DispatchQueue(label: "kudzu.locate")
    private var locating = false
    private var refreshAgain = false

    private static let setupKey = "setupDone"
    private var started = false
    private var welcome: WelcomeWindow?

    private var enabled = true
    private let settings = Settings()
    private var settingsWindow: SettingsWindow?
    private var squirrelTimer: Timer?, findTimer: Timer?
    private let journal = Journal(store: .standard)
    private var journalWindow: JournalWindow?
    private let perches = PerchKeeper()
    private let watcher = WorldWatcher()
    private let groundPlay = GroundPlay()

    private lazy var shapes = IconShapeStore { [weak self] in self?.render() }
    private var plants: [String: Plant] = [:]
    /// What's drawn right now, by icon.
    private var items: [PlantItem] = []

    private var files: [String: DesktopFile] = [:]
    private var placements: [IconPlacement] = []
    private var stackMembers: [String: [DesktopFile]] = [:]
    private var stacksGroupedBy: String?
    /// The plant each placed file last had (its own or its stack's), so it can
    /// bloom once the file is dealt with. nil means it was still loading.
    private var lastSeen: [String: (stage: Stage, plant: PlantItem?)] = [:]

    private var activeSource = "none"
    private var lastError: Error?
    /// Whether the icons have been found, so there's something to go by.
    private var located = false
    private var lastLocateMs: Double = 0

    /// `--debug` prints the state to stdout whenever it changes.
    private let printsState = CommandLine.arguments.contains("--debug")
    private var lastPrinted = ""

    // MARK: Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        OldCopies.quitOthers()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "🌿"
        statusItem.button?.setAccessibilityLabel("Kudzu")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        NSApp.mainMenu = shortcuts()
        rebuildWindows()
        settings.onChange = { [weak self] in self?.updateWatcher(); self?.scheduleSquirrel(); self?.scheduleFind(); self?.render() }

        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)

        NotificationCenter.default.addObserver(
            self, selector: #selector(updateMotion), name: NSWindow.didChangeOcclusionStateNotification, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(updateMotion), name: .NSProcessInfoPowerStateDidChange, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(updateMotion), name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)

        // For testing: open … --args -pretendOld YES -squirrelSeconds 10
        scanner.demoAges = UserDefaults.standard.bool(forKey: "pretendOld")
        if AXIsProcessTrusted() || UserDefaults.standard.bool(forKey: Self.setupKey) { start() }
        if !UserDefaults.standard.bool(forKey: Self.setupKey) { showWelcome() }
        DispatchQueue.main.async { OldCopies.offerToRemove() }
    }

    /// Opening the app again is how people look for a menu bar app they've lost.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showWelcome()
        return false
    }

    /// Begins watching the desktop. macOS may ask for permission here, so on a first
    /// launch it waits until the welcome window has explained why.
    private func start() {
        guard !started else { return }
        started = true
        if enabled { monitor.start() }
        watcher.onChange = { [weak self] in self?.render() }
        watcher.onPower = { [weak self] in if self?.effects.contains(.battery) == true { self?.windows.forEach { $0.overlayView.perk() } } }
        watcher.onReturn = { [weak self] in if self?.effects.contains(.party) == true { self?.windows.forEach { $0.overlayView.party() } } }
        watcher.onAway = { [weak self] in self?.perches.rest($0) }
        updateWatcher()
        scheduleSquirrel()
        scheduleFind()
    }

    private func updateWatcher() { if enabled, started, !effects.isDisjoint(with: Effects.world.union(Effects.windows)) { watcher.start() } else { watcher.stop() } }

    @objc private func showWelcome() {
        if welcome == nil {
            let model = WelcomeModel(
                folder: scanner.desktopURL,
                onAccessChange: { [weak self] in
                    guard let self else { return }
                    // Watching has to begin again to use a permission it didn't have.
                    if self.started, self.enabled { self.monitor.start() } else { self.start() }
                },
                onPreview: { [weak self] in self?.setDemo($0) },
                plays: effects.contains(.plant),
                onPlays: { [weak self] on in
                    guard let self else { return }
                    var switches = self.settings.switches
                    for e in [Effect.plant, .shake] { switches[e] = on }
                    self.settings.switches = switches
                })
            welcome = WelcomeWindow(model: model) { [weak self] in
                guard let self else { return }
                self.welcome = nil
                UserDefaults.standard.set(true, forKey: Self.setupKey)
                if model.preview { self.setDemo(false) }
                self.start()
                self.refresh()
            }
        }
        NSApp.activate(ignoringOtherApps: true)
        welcome?.makeKeyAndOrderFront(nil)
    }

    @objc private func screensChanged() {
        rebuildWindows()
        perches.screensChanged()
        render()
        refresh()
    }

    private func rebuildWindows() {
        windows.forEach { $0.orderOut(nil) }
        windows = NSScreen.screens.map { OverlayWindow(screen: $0) }
        for w in windows {
            if enabled { w.orderFrontRegardless() }
            w.overlayView.groundMenu = { [weak self, weak w] in w.flatMap { self?.groundMenu($0.overlayView) } ?? NSMenu() }
            w.overlayView.onFind = { [weak self] in self?.journal.add($0) ?? false }
        }
    }

    // MARK: Data

    private func refresh() {
        guard enabled, started else { return }
        // Don't drop a change that arrives while a check is running.
        guard !locating else { refreshAgain = true; return }

        let newFiles = scanner.scan()
        stacksGroupedBy = desktopStackGrouping()

        // Without knowing where the icons are there's nothing to draw on, and nothing to keep clear of.
        guard AXIsProcessTrusted() else {
            activeSource = "none"
            return apply(files: newFiles, placements: [], error: LocatorError.notTrusted)
        }
        let locator = axLocator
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
        // Finder restarting is no reason to clear the desktop. Losing the permission is.
        let refused = error as? LocatorError == .notTrusted
        if error == nil || refused { placements = newPlacements; located = !refused }
        lastError = error

        let placed = Set(placements.filter { $0.kind == .file }.map(\.name))
        stackMembers = stackGrouping.assign(
            files.values.filter { !placed.contains($0.name) },
            toStacks: placements.filter { $0.kind == .stack }.map(\.name),
            groupedBy: stacksGroupedBy)
        if let newFiles { shapes.keepOnly(Set(newFiles.keys)) }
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
        // Several files leaving one stack are still one bloom.
        var bloomed: Set<String> = []
        for plant in handled.values.filter({ $0.stage > .fresh }).compactMap(\.plant) where bloomed.insert(plant.id).inserted {
            bloom(plant)
        }
    }

    private func bloom(_ item: PlantItem) {
        guard effects.contains(.bloom) else { return }
        let squirrel = effects.contains(.peeks) && Growth(days: item.days).hidesSquirrel
        windows.forEach { $0.overlayView.play(.bloom(squirrel: squirrel), item) }
    }

    // MARK: Rendering

    private func render() {
        let effects = self.effects
        items = effects.contains(.growth) ? placements.compactMap(plantItem) : []
        for p in placements {
            let item = items.first { $0.id == p.id }
            for file in members(of: p) { lastSeen[file.name] = (file.stage, item) }
        }
        let ids = Set(placements.map(\.id))
        plants = plants.filter { ids.contains($0.key) }
        let live = enabled && started
        let dressed = live && located ? placements.map(backdropIcon) : nil
        perches.show(live && !effects.isDisjoint(with: .windows) ? (scene, settings.style, effects) : nil, world: watcher.world)
        // While it isn't sure where the icons are, every click is Finder's.
        groundPlay.show(live && located && lastError == nil && !effects.isDisjoint(with: .pointer) ? windows : [])
        for w in windows {
            w.overlayView.visitors = effects.contains(.peeks)
            w.overlayView.items = enabled ? items : []
            w.overlayView.setBackdrop(dressed, scene: scene, style: settings.style, world: watcher.world, effects: effects)
        }
    }

    /// Power changes can arrive on any thread.
    @objc private func updateMotion() {
        DispatchQueue.main.async { [weak self] in
            self?.windows.forEach { $0.overlayView.updateMotion() }
            self?.printState()
        }
    }

    private var effects: Effects { settings.effects }
    private var scene: Scene { settings.scenery.scene() }

    /// The scenery is for everything, however recently it was used.
    private func backdropIcon(_ p: IconPlacement) -> BackdropIcon {
        // Two disks can have the same name.
        BackdropIcon(id: p.kind == .other ? "\(p.id) \(p.frame)" : p.id, frame: p.frame, shape: members(of: p).first.flatMap { shape(of: p, $0) })
    }

    /// nil until the icon's outline has loaded.
    private func shape(of p: IconPlacement, _ file: DesktopFile) -> IconShape? {
        if p.kind == .stack { return .stack }
        return shapes.shape(for: scanner.desktopURL.appendingPathComponent(file.name), version: file.lastTouched)
    }

    /// nil when nothing grows there: a fresh file (in most sceneries), a disk, an expanded stack, or
    /// an icon whose outline hasn't loaded yet.
    private func plantItem(_ p: IconPlacement) -> PlantItem? {
        // A stack looks as bad as the most neglected file inside it.
        guard let file = members(of: p).max(by: { $0.daysIgnored < $1.daysIgnored }), file.stage > .fresh || scene.dressesFreshFiles,
              let shape = shape(of: p, file) else { return nil }
        if plants[p.id]?.shape !== shape { plants[p.id] = Plant(seed: stableHash(p.name), shape: shape) }
        return plants[p.id].map { PlantItem(id: p.id, frame: p.frame, days: file.daysIgnored, style: settings.style, scene: scene, plant: $0) }
    }

    // MARK: Squirrel

    /// One visit every few minutes, at an unpredictable moment.
    private func scheduleSquirrel() {
        squirrelTimer?.invalidate(); squirrelTimer = nil
        guard enabled, started, effects.contains(.peeks) || effects.contains(.run) else { return }
        let fixed = UserDefaults.standard.double(forKey: "squirrelSeconds")
        let timer = Timer(timeInterval: fixed > 0 ? fixed : .random(in: 60...210), repeats: false) { [weak self] _ in
            // Most of them are asleep at night.
            let asleep = self.map { $0.effects.contains(.light) && $0.watcher.world.light == .night && fixed == 0 && Int.random(in: 0..<3) > 0 } ?? false
            if !asleep, !ProcessInfo.processInfo.isLowPowerModeEnabled { self?.showSquirrel(anywhere: false) }
            self?.scheduleSquirrel()
        }
        timer.tolerance = fixed > 0 ? 0 : 30
        RunLoop.main.add(timer, forMode: .common)
        squirrelTimer = timer
    }

    @objc private func callSquirrel() { showSquirrel(anywhere: true) }

    private var squirrelHomes: [PlantItem] { effects.contains(.peeks) ? items.filter { Growth(days: $0.days).hidesSquirrel } : [] }

    private var canVisit: Bool { !squirrelHomes.isEmpty || effects.contains(.run) }

    private func showSquirrel(anywhere: Bool) {
        guard enabled, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
              let top = NSScreen.screens.first?.frame.height else { return }
        // Along a window or out of an old file, whichever is possible.
        if effects.contains(.run), squirrelHomes.isEmpty || Bool.random(), perches.run() { return }
        // Preferably where someone can see it, not behind a window.
        let homes = squirrelHomes
        let visible = homes.filter {
            IconHitTest.reachesDesktop(NSPoint(x: $0.frame.midX, y: top - $0.frame.minY + 8))
        }
        guard let home = visible.randomElement() ?? (anywhere ? homes.randomElement() : nil) else {
            if effects.contains(.run) { _ = perches.run() }
            return
        }
        windows.forEach { $0.overlayView.play(.peek, home) }
    }

    // MARK: Rare finds

    /// One every half hour or so, and the very first one sooner. If nobody could
    /// see it, it tries again a minute later.
    private func scheduleFind(retry: Bool = false) {
        // Changing a setting doesn't start the wait again.
        if !retry, findTimer != nil, enabled, effects.contains(.finds) { return }
        findTimer?.invalidate(); findTimer = nil
        guard enabled, started, effects.contains(.finds) else { return }
        let fixed = UserDefaults.standard.double(forKey: "findSeconds")   // for testing
        let wait = fixed > 0 ? fixed : retry ? 60 : journal.found.isEmpty ? .random(in: 180...480) : .random(in: 1200...2700)
        let timer = Timer(timeInterval: wait, repeats: false) { [weak self] _ in
            guard let self else { return }
            self.findTimer = nil
            self.scheduleFind(retry: !self.showFind(counts: true))
        }
        timer.tolerance = fixed > 0 ? 0 : 20
        RunLoop.main.add(timer, forMode: .common)
        findTimer = timer
    }

    private func showFind(counts: Bool) -> Bool {
        let find = journal.next(in: scene)
        return windows.shuffled().contains { $0.overlayView.offer(find, counts: counts, stay: counts ? 90 : 20) }
    }

    @objc private func previewFind() { _ = showFind(counts: false) }

    @objc private func showJournal() {
        let window = journalWindow ?? JournalWindow(journal: journal, settings: settings)
        journalWindow = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private var status: String {
        if let lastError {
            return "⚠️ \(lastError.localizedDescription)"
        }
        let missing = unplacedFiles.count
        return "\(files.count) files" + (missing > 0 ? " · \(missing) not placed" : "")
            + String(format: " · %@ · %.0f ms", activeSource, lastLocateMs)
    }

    // MARK: Menu

    /// Built only when opened, so background refreshes don't touch it.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        // Only when something's wrong.
        if !AXIsProcessTrusted() {
            menu.addItem(item("Finish Setup…", #selector(showWelcome)))
            menu.addItem(.separator())
        } else if let lastError {
            menu.addItem(NSMenuItem(title: "⚠️ \(lastError.localizedDescription)", action: nil, keyEquivalent: ""))
            menu.addItem(.separator())
        }
        // Easy to forget, and then the app looks broken.
        if isPreviewing { menu.addItem(item("Stop Preview", #selector(stopPreview))); menu.addItem(.separator()) }
        menu.addItem(item("Show Kudzu", #selector(toggleEnabled), state: enabled))
        menu.addItem(.separator())
        let scenery = choices("Scenery", (Scenery.places + Scenery.seasons).map { ($0.title, $0.rawValue, $0 == settings.scenery) }, #selector(pickScenery(_:)))
        scenery.submenu?.insertItem(.separator(), at: Scenery.places.count)
        menu.addItem(scenery)
        menu.addItem(choices("Style", ArtStyle.allCases.map { ($0.title, $0.rawValue, $0 == settings.style) }, #selector(pickStyle(_:))))
        menu.addItem(submenu("Preview", previews()))
        menu.addItem(.separator())
        menu.addItem(item("Journal…", #selector(showJournal)))
        menu.addItem(item("Settings…", #selector(showSettings), key: ","))
        menu.addItem(submenu("Help", [item("Welcome Guide", #selector(showWelcome)), .separator(), item("Refresh Desktop", #selector(refreshNow), key: "r"), item("Copy Debug Info", #selector(copyDebug))]))
        menu.addItem(.separator())
        menu.addItem(item("Quit Kudzu", #selector(quit), key: "q"))
    }

    private var isPreviewing: Bool { scanner.demoAges || watcher.pretend != WorldWatcher.truth }

    @objc private func stopPreview() {
        watcher.pretend = WorldWatcher.truth
        if scanner.demoAges { setDemo(false) }
    }

    /// To see things without waiting for them. Greyed out if they can't happen now.
    private func previews() -> [NSMenuItem] {
        let now = watcher.pretend, live = enabled && started
        func add(_ title: String, _ action: Selector, _ possible: Bool, state: Bool? = nil, value: String? = nil, tag: Int = 0) -> NSMenuItem {
            let mi = item(title, action, state: state)
            mi.representedObject = value; mi.tag = tag
            if !live || !possible { mi.action = nil }
            return mi
        }
        let lights = World.Light.allCases.map { add($0.rawValue.capitalized, #selector(pretendLight(_:)), effects.contains(.light), state: now.light == $0, value: $0.rawValue) }
        let time = submenu("Time of Day", [add("Current Time", #selector(pretendLight(_:)), effects.contains(.light), state: now.light == nil), .separator()] + lights)
        return [
            add(scene.visitor, #selector(callSquirrel), canVisit),
            add("Flowers", #selector(previewBloom), effects.contains(.bloom)),
            add("Rare Find", #selector(previewFind), effects.contains(.finds) && !watcher.world.hot),
            add("Party", #selector(pretendReturn), effects.contains(.party)),
            .separator(),
            add("All Files Old", #selector(toggleDemo), effects.contains(.growth), state: scanner.demoAges),
            time,
            add("Low Battery", #selector(pretendState(_:)), effects.contains(.battery), state: now.thirsty, tag: 0),
            add("Hot or Busy Mac", #selector(pretendState(_:)), effects.contains(.heat), state: now.hot, tag: 1),
            add("Disk Almost Full", #selector(pretendState(_:)), effects.contains(.disk), state: now.crowded, tag: 2),
            add("Not Restarted for Days", #selector(pretendState(_:)), effects.contains(.webs), state: now.webs, tag: 3)
        ]
    }

    /// Never seen, but without it ⌘W and ⌘Q do nothing in the app's windows.
    private func shortcuts() -> NSMenu {
        let menu = NSMenu()
        menu.items = [submenu("", [item("Quit Kudzu", #selector(quit), key: "q")]),
                      submenu("Window", [NSMenuItem(title: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")])]
        return menu
    }

    private func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let parent = NSMenuItem(title: title, action: nil, keyEquivalent: ""), menu = NSMenu()
        menu.items = items
        parent.submenu = menu
        return parent
    }

    @objc private func pretendLight(_ sender: NSMenuItem) { watcher.pretend.light = (sender.representedObject as? String).flatMap(World.Light.init) }
    @objc private func pretendState(_ sender: NSMenuItem) {
        switch sender.tag {
        case 0: watcher.pretend.thirsty.toggle()
        case 1: watcher.pretend.hot.toggle()
        case 2: watcher.pretend.crowded.toggle()
        default: watcher.pretend.webs.toggle()
        }
    }
    @objc private func pretendReturn() { windows.forEach { $0.overlayView.party() } }

    private func choices(_ title: String, _ list: [(String, String, Bool)], _ action: Selector) -> NSMenuItem {
        let parent = NSMenuItem(title: title, action: nil, keyEquivalent: ""), menu = NSMenu()
        for (name, value, on) in list {
            let mi = item(name, action, state: on)
            mi.representedObject = value
            menu.addItem(mi)
        }
        parent.submenu = menu
        return parent
    }

    private func item(_ title: String, _ action: Selector, state: Bool? = nil, key: String = "") -> NSMenuItem {
        let mi = NSMenuItem(title: title, action: action, keyEquivalent: key)
        mi.target = self
        if let state { mi.state = state ? .on : .off }
        return mi
    }

    /// The ground takes right-clicks too, so it offers something of its own.
    private func groundMenu(_ view: OverlayView) -> NSMenu {
        let menu = NSMenu(), planted = windows.contains(where: \.overlayView.hasGarden)
        let clear = !planted && windows.contains(where: \.overlayView.canRestoreGarden) ? item("Put Plants Back", #selector(restoreGarden)) : item("Remove All \(scene.title) Plants", #selector(clearGarden))
        if clear.action == #selector(clearGarden), !planted { clear.action = nil }
        let feed = item("Feed the \(scene.visitor)s", #selector(feedAnimals(_:)))
        feed.representedObject = view
        if !view.canFeed { feed.action = nil }
        menu.addItem(feed)
        menu.addItem(clear)
        menu.addItem(.separator())
        let visit = item("Show \(scene.visitor)", #selector(callSquirrel))
        if !canVisit { visit.action = nil }
        menu.addItem(visit)
        menu.addItem(.separator())
        menu.addItem(item("Settings…", #selector(showSettings)))
        return menu
    }

    @objc private func feedAnimals(_ sender: NSMenuItem) { (sender.representedObject as? OverlayView)?.feed() }

    @objc private func restoreGarden() { windows.forEach { $0.overlayView.restoreGarden() } }

    @objc private func clearGarden() { windows.forEach { $0.overlayView.clearGarden() } }

    @objc private func toggleEnabled() {
        enabled.toggle()
        if enabled {
            // Whatever happened while hidden shouldn't bloom now.
            lastSeen = [:]
            windows.forEach { $0.orderFrontRegardless() }
            if started { monitor.start() }
        } else {
            monitor.stop()
            windows.forEach { $0.orderOut(nil) }
        }
        updateWatcher()
        scheduleSquirrel()
        scheduleFind()
        render()
    }

    @objc private func toggleDemo() { setDemo(!scanner.demoAges) }

    private func setDemo(_ on: Bool) {
        scanner.demoAges = on
        lastSeen = [:]
        refresh()
    }

    @objc private func pickStyle(_ sender: NSMenuItem) {
        (sender.representedObject as? String).flatMap(ArtStyle.init).map { settings.style = $0 }
    }

    @objc private func pickScenery(_ sender: NSMenuItem) {
        (sender.representedObject as? String).flatMap(Scenery.init).map { settings.scenery = $0 }
    }

    @objc private func showSettings() {
        let window = settingsWindow ?? SettingsWindow(settings: settings)
        settingsWindow = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    @objc private func previewBloom() { items.filter { Growth(days: $0.days).dust > 0 }.forEach(bloom) }

    @objc private func refreshNow() { refresh() }

    /// Everything needed to diagnose misalignment, ready to paste.
    @objc private func copyDebug() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString("Status: \(status)\n" + debugText(names: false), forType: .string)
    }

    private func printState() {
        guard printsState else { return }
        let text = debugText(names: true)
        guard text != lastPrinted else { return }
        lastPrinted = text
        print("[\(Date())]\n\(text)")
        fflush(stdout)
    }

    /// Without `names`, files and displays only get numbers, so it can be posted anywhere.
    private func debugText(names: Bool) -> String {
        DebugText.make(DebugText(source: activeSource, stacks: stacksGroupedBy, notes: ["Scenery: \(settings.scenery) (\(scene)), world: \(watcher.world), moving: \(windows.map(\.overlayView.isMoving))"] + (lastError.map { ["Error: \($0.localizedDescription)"] } ?? []),
                                 screens: NSScreen.screens.map { ($0.localizedName, $0.frame, $0.backingScaleFactor) },
                                 icons: placements.map { ($0, members(of: $0)) }, unplaced: unplacedFiles), names: names)
    }

    @objc private func quit() { NSApp.terminate(nil) }
}
