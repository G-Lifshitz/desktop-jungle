import AppKit
import IOKit.ps

/// How the Mac is doing, as far as the scenery cares.
struct World: Equatable {
    enum Light: String, CaseIterable { case dawn, day, dusk, night }
    var light = Light.day
    /// The battery is low and nothing is charging it.
    var thirsty = false
    /// Hot, or working hard for a while.
    var hot = false
    /// The disk is nearly full.
    var crowded = false
    /// 0 to 3, for days without a restart.
    var webs = 0

    /// Roughly right for the middle latitudes; the app never asks where you are.
    static func light(at date: Date, calendar: Calendar = .current, south: Bool = Scenery.isSouthern) -> Light {
        let day = Double(calendar.ordinality(of: .day, in: .year, for: date) ?? 80)
        let noon = 12.2 + calendar.timeZone.daylightSavingTimeOffset(for: date) / 3600
        let half = 6.1 + 1.6 * sin((day - 80) / 365 * 2 * .pi) * (south ? -1 : 1)
        let c = calendar.dateComponents([.hour, .minute], from: date), hour = Double(c.hour ?? 12) + Double(c.minute ?? 0) / 60
        switch hour {
        case noon - half - 0.6 ..< noon - half + 0.7: return .dawn
        case noon - half + 0.7 ..< noon + half - 0.7: return .day
        case noon + half - 0.7 ..< noon + half + 0.7: return .dusk
        default: return .night
        }
    }

    static func webs(afterDays days: Double) -> Int { days >= 14 ? 3 : days >= 7 ? 2 : days >= 3 ? 1 : 0 }

    /// 0 is a new moon, 0.5 a full one.
    static func moonPhase(_ date: Date) -> Double {
        let months = (date.timeIntervalSince1970 - 947_182_440) / 86_400 / 29.530588   // new moon of 6 January 2000
        return months - months.rounded(.down)
    }
}

/// Says when it's been busy or calm for long enough, so one short spike changes nothing.
struct Effort {
    private(set) var hard = false
    private var run = 0
    mutating func add(_ load: Double) {
        let against = hard ? load < 0.4 : load > 0.7
        run = against ? run + 1 : 0
        if run >= 4 { hard.toggle(); run = 0 }
    }
}

/// Keeps `World` up to date. macOS announces most changes; one slow check covers the rest.
final class WorldWatcher {
    private(set) var world = World()
    var onChange: () -> Void = {}
    /// The charger was plugged in.
    var onPower: () -> Void = {}
    /// Someone is back after a long break.
    var onReturn: () -> Void = {}
    /// The screen went to sleep or was locked, or is back.
    var onAway: (Bool) -> Void = { _ in }
    /// What the Pretend menu asks for, on top of what's true.
    var pretend: (light: World.Light?, thirsty: Bool, hot: Bool, crowded: Bool, webs: Bool) = WorldWatcher.truth { didSet { look() } }

    static let truth: (light: World.Light?, thirsty: Bool, hot: Bool, crowded: Bool, webs: Bool) = (nil, false, false, false, false)
    static let longBreak: TimeInterval = 30 * 60
    private var timer: Timer?, powerSource: CFRunLoopSource?, tokens: [(NotificationCenter, NSObjectProtocol)] = []
    private var effort = Effort(), ticks: (busy: Double, all: Double)?, diskFull = false, diskChecked = Date.distantPast
    private var charging: Bool?, leftAt: Date?

    func start() {
        guard timer == nil else { return }
        let args = UserDefaults.standard   // For testing: open … --args -light night -thirsty YES
        pretend = (World.Light(rawValue: args.string(forKey: "light") ?? ""), args.bool(forKey: "thirsty"), args.bool(forKey: "hot"), args.bool(forKey: "crowded"), args.bool(forKey: "webs"))
        let timer = Timer(timeInterval: 30, repeats: true) { [weak self] _ in self?.tick() }
        timer.tolerance = 10
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        let me = Unmanaged.passUnretained(self).toOpaque()
        powerSource = IOPSNotificationCreateRunLoopSource({ Unmanaged<WorldWatcher>.fromOpaque($0!).takeUnretainedValue().look() }, me)?.takeRetainedValue()
        powerSource.map { CFRunLoopAddSource(CFRunLoopGetMain(), $0, .commonModes) }
        func on(_ center: NotificationCenter, _ name: Notification.Name, _ body: @escaping (WorldWatcher) -> Void) {
            tokens.append((center, center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self.map(body) }))
        }
        on(.default, ProcessInfo.thermalStateDidChangeNotification) { $0.look() }
        on(.default, .NSSystemClockDidChange) { $0.look() }
        let desk = NSWorkspace.shared.notificationCenter, all = DistributedNotificationCenter.default()
        on(desk, NSWorkspace.screensDidSleepNotification) { $0.left() }
        on(all, .init("com.apple.screenIsLocked")) { $0.left() }
        on(desk, NSWorkspace.screensDidWakeNotification) { w in
            w.look()
            // If it's locked, wait until someone unlocks it.
            let locked = (CGSessionCopyCurrentDictionary() as? [String: Any])?["CGSSessionScreenIsLocked"] as? Bool ?? false
            if !locked { w.returned() }
        }
        on(all, .init("com.apple.screenIsUnlocked")) { $0.returned() }
        tick()
    }

    func stop() {
        timer?.invalidate(); timer = nil
        powerSource.map { CFRunLoopRemoveSource(CFRunLoopGetMain(), $0, .commonModes) }; powerSource = nil
        tokens.forEach { $0.0.removeObserver($0.1) }; tokens = []
        effort = Effort(); ticks = nil; charging = nil; leftAt = nil
        onAway(false)
    }

    private func left() { onAway(true); if leftAt == nil { leftAt = Date() } }

    private func returned() {
        onAway(false)
        if let leftAt, Date().timeIntervalSince(leftAt) >= Self.longBreak { onReturn() }
        leftAt = nil
    }

    private func tick() {
        if let now = Self.cpuTicks() {
            if let old = ticks, now.all > old.all { effort.add((now.busy - old.busy) / (now.all - old.all)) }
            ticks = now
        }
        if Date().timeIntervalSince(diskChecked) > 600 { diskChecked = Date(); diskFull = Self.freeSpace() < (diskFull ? 0.12 : 0.1) }
        look()
    }

    private func look() {
        let battery = Self.battery(), plugged = battery?.plugged ?? true
        if charging == false, plugged { onPower() }
        charging = plugged
        var new = World(light: World.light(at: Date()))
        new.thirsty = battery.map { !$0.plugged && $0.level <= 0.2 } ?? false
        new.hot = effort.hard || ProcessInfo.processInfo.thermalState.rawValue >= ProcessInfo.ThermalState.serious.rawValue
        new.crowded = diskFull
        new.webs = World.webs(afterDays: Self.daysRunning())
        if let l = pretend.light { new.light = l }
        if pretend.thirsty { new.thirsty = true }
        if pretend.hot { new.hot = true }
        if pretend.crowded { new.crowded = true }
        if pretend.webs { new.webs = 3 }
        guard new != world else { return }
        world = new
        onChange()
    }

    // MARK: Asking macOS

    /// nil on a Mac without a battery.
    static func battery() -> (level: Double, plugged: Bool)? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(), let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for s in list {
            guard let d = IOPSGetPowerSourceDescription(info, s)?.takeUnretainedValue() as? [String: Any], d[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let now = d[kIOPSCurrentCapacityKey] as? Double, let most = d[kIOPSMaxCapacityKey] as? Double, most > 0 else { continue }
            return (now / most, d[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue)
        }
        return nil
    }

    private static func cpuTicks() -> (busy: Double, all: Double)? {
        var load = host_cpu_load_info(), n = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.stride / MemoryLayout<integer_t>.stride)
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        let ok = withUnsafeMutablePointer(to: &load) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { host_statistics(host, HOST_CPU_LOAD_INFO, $0, &n) } }
        guard ok == KERN_SUCCESS else { return nil }
        let t = load.cpu_ticks, busy = Double(t.0) + Double(t.1) + Double(t.3)
        return (busy, busy + Double(t.2))
    }

    /// The part of the disk that's free, counting what macOS would clear out by itself.
    private static func freeSpace() -> Double {
        let home = FileManager.default.homeDirectoryForCurrentUser
        guard let v = try? home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey]),
              let free = v.volumeAvailableCapacityForImportantUsage, let all = v.volumeTotalCapacity, all > 0, free > 0 else { return 1 }
        return Double(free) / Double(all)
    }

    private static func daysRunning() -> Double {
        var t = timeval(), size = MemoryLayout<timeval>.stride
        guard sysctlbyname("kern.boottime", &t, &size, nil, 0) == 0, t.tv_sec > 0 else { return 0 }
        return (Date().timeIntervalSince1970 - Double(t.tv_sec)) / 86_400
    }
}
