import Foundation

/// The user's choices. Saved as soon as they change.
final class Settings: ObservableObject {
    @Published var scenery: Scenery { didSet { save(scenery.rawValue, "scenery") } }
    @Published var style: ArtStyle { didSet { save(style.rawValue, "artStyle") } }
    @Published var switches: Switches { didSet { save(switches.off.sorted(), "effectsOff") } }
    var effects: Effects { switches.effects }
    var onChange: () -> Void = {}
    private let store: UserDefaults

    init(store: UserDefaults = .standard) {
        self.store = store
        scenery = Scenery(rawValue: store.string(forKey: "scenery") ?? "") ?? .jungle
        style = ArtStyle(rawValue: store.string(forKey: "artStyle") ?? "") ?? .botanical
        if let off = store.stringArray(forKey: "effectsOff") {
            var all = Set(off)
            // The glow at sunset used to go with this one.
            if all.contains(Effect.darkness.rawValue), !store.bool(forKey: "knowsSunset") { all.insert(Effect.sunset.rawValue) }
            switches = Switches(off: all)
        } else {
            // Earlier versions had a few broad switches.
            var old = Switches()
            func wasOff(_ key: String) -> Bool { store.object(forKey: key) != nil && !store.bool(forKey: key) }
            if wasOff("squirrels") { old[.peeks] = false; old[.run] = false }
            if wasOff("windows") { Effects.windows.forEach { old[$0] = false } }
            if wasOff("ground") { Effects.ground.forEach { old[$0] = false } }
            if wasOff("world") { Effects.world.forEach { old[$0] = false } }
            switches = old
        }
        store.set(true, forKey: "knowsSunset")
    }

    private func save(_ value: Any, _ key: String) { store.set(value, forKey: key); onChange() }
}
