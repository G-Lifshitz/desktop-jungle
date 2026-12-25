import Foundation

/// Something rare that turns up on the ground. The raw values are saved, so they stay as they are.
enum Find: String, CaseIterable {
    case toucan, frog, idol
    case fox, deer, blueMushroom
    case scorpion, camel, lamp
    case seahorse, octopus, chest
    case arcticFox, seal, present
    case duckling, snail, egg
    case turtle, seagull, bottle
    case hedgehog, raccoon, goldenAcorn

    var scene: Scene {
        switch self {
        case .toucan, .frog, .idol: return .jungle
        case .fox, .deer, .blueMushroom: return .forest
        case .scorpion, .camel, .lamp: return .desert
        case .seahorse, .octopus, .chest: return .ocean
        case .arcticFox, .seal, .present: return .snow
        case .duckling, .snail, .egg: return .spring
        case .turtle, .seagull, .bottle: return .summer
        case .hedgehog, .raccoon, .goldenAcorn: return .autumn
        }
    }

    var name: String {
        switch self {
        case .frog: return "Tree Frog"
        case .idol: return "Golden Idol"
        case .blueMushroom: return "Blue Mushroom"
        case .lamp: return "Oil Lamp"
        case .chest: return "Treasure Chest"
        case .arcticFox: return "Arctic Fox"
        case .egg: return "Painted Egg"
        case .bottle: return "Message in a Bottle"
        case .goldenAcorn: return "Golden Acorn"
        default: return rawValue.capitalized
        }
    }

    /// Things keep still; animals don't.
    var isAlive: Bool { ![.idol, .blueMushroom, .lamp, .chest, .present, .egg, .bottle, .goldenAcorn].contains(self) }

    static func all(in scene: Scene) -> [Find] { allCases.filter { $0.scene == scene } }
}

/// What has been found, and when. Kept in the app's own preferences.
final class Journal: ObservableObject {
    @Published private(set) var found: [Find: Date]
    private let store: UserDefaults?

    init(store: UserDefaults? = nil) {
        self.store = store
        let saved = store?.dictionary(forKey: "finds") as? [String: Date] ?? [:]
        found = Dictionary(uniqueKeysWithValues: saved.compactMap { k, v in Find(rawValue: k).map { ($0, v) } })
    }

    /// Returns whether it's new. The first date stays.
    @discardableResult
    func add(_ find: Find, on date: Date = Date()) -> Bool {
        guard found[find] == nil else { return false }
        found[find] = date
        store?.set(Dictionary(uniqueKeysWithValues: found.map { ($0.key.rawValue, $0.value) }), forKey: "finds")
        return true
    }

    /// Mostly something that's still missing.
    func next(in scene: Scene) -> Find {
        let all = Find.all(in: scene), missing = all.filter { found[$0] == nil }
        return (missing.isEmpty || Int.random(in: 0..<5) == 0 ? all : missing).randomElement()!
    }
}
