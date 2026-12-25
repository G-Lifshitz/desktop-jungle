import Foundation

/// Everything the app draws or does, each with its own switch. The raw values are
/// saved, so they stay as they are.
enum Effect: String, CaseIterable {
    case growth, bloom, peeks
    case hills, props, toppings, volcano, drift, fireflies, butterflies, fish, roller, residents
    case plant, shake, brush, finds, feed
    case settle, land, run, hop
    case light, sunset, darkness, moon, owl, sleeper, glow, battery, heat, disk, party, webs

    /// What has to be on for this one to make sense.
    var needs: [Effect] {
        switch self {
        case .bloom, .peeks: return [.growth]
        case .props, .volcano, .roller, .residents, .plant, .shake, .brush, .finds, .disk, .party: return [.hills]
        case .fireflies, .moon: return [.light]
        case .feed: return [.residents]
        case .hop: return [.run]
        case .owl: return [.light, .props]
        case .sunset, .darkness, .sleeper, .glow: return [.light, .hills]
        default: return []
        }
    }

    // The scenery's own parts, in the order Settings lists them.
    static let byDay: [Effect] = [.hills, .props, .residents, .volcano, .drift, .toppings, .butterflies, .fish, .roller]
    static let byNight: [Effect] = [.sunset, .darkness, .moon, .fireflies, .glow, .owl, .sleeper]

    /// What this part is called in a scenery. nil if that scenery hasn't got it.
    func name(in scene: Scene) -> String? {
        switch self {
        case .hills: return [.ocean: "Sea floor", .summer: "Beach"][scene] ?? "Ground"
        case .props:
            switch scene {
            case .jungle: return "Banana plants"
            case .forest: return "Pine trees"
            case .desert: return "Cacti"
            case .ocean: return "Coral"
            case .snow: return "Snowman"
            case .spring: return "Flowers"
            case .summer: return "Palm trees"
            case .autumn: return "Pumpkins"
            }
        case .volcano: return scene == .jungle ? "Volcano" : nil
        case .drift: return [.snow: "Falling snow", .autumn: "Falling leaves", .spring: "Falling petals", .forest: "Falling pine needles", .ocean: "Bubbles"][scene]
        case .toppings: return [.snow: "Snow on icons", .autumn: "Leaves on icons", .spring: "Petals on icons", .forest: "Pine needles on icons"][scene]
        case .butterflies: return [.jungle, .forest, .spring, .summer].contains(scene) ? "Butterflies" : nil
        case .fish: return scene == .ocean ? "Fish" : nil
        case .roller: return [.desert: "Tumbleweed", .summer: "Beach ball"][scene]
        case .residents: return scene.visitor + "s"
        case .fireflies: return [.jungle, .forest, .spring, .summer, .autumn].contains(scene) ? "Fireflies" : nil
        case .glow: return scene == .ocean ? "Jellyfish" : [.jungle, .forest, .spring, .autumn].contains(scene) ? "Glowing mushrooms" : nil
        case .sunset: return "Glow at sunrise and sunset"
        case .darkness: return "Darker desktop"
        case .moon: return scene == .ocean ? nil : "Moon and stars"
        case .owl: return scene == .ocean ? nil : "Owl"
        case .sleeper: return "Sleeping \(scene.visitor.lowercased())"
        default: return nil
        }
    }
}

typealias Effects = Set<Effect>

extension Effects {
    static let all = Effects(Effect.allCases)
    static let ground: Effects = [.plant, .shake, .brush]
    /// What the overlay has to know the pointer for.
    static let pointer = ground.union([.residents, .finds])
    static let windows: Effects = [.settle, .land, .run, .hop]
    /// The ones that depend on the time or how the Mac is doing.
    static let world: Effects = [.light, .battery, .heat, .disk, .party, .webs]
}

/// What the user switched off. New effects start switched on.
struct Switches: Equatable {
    var off: Set<String> = []
    subscript(_ e: Effect) -> Bool {
        get { !off.contains(e.rawValue) }
        set { if newValue { off.remove(e.rawValue) } else { off.insert(e.rawValue) } }
    }
    func isOn(_ e: Effect) -> Bool { self[e] && e.needs.allSatisfy(isOn) }
    var effects: Effects { Effects(Effect.allCases.filter(isOn)) }
    /// The first thing that keeps this one from working, if any.
    func missing(_ e: Effect) -> Effect? { e.needs.first { !isOn($0) } }
}

extension World {
    /// Without what the user switched off.
    func only(_ e: Effects) -> World {
        World(light: e.contains(.light) ? light : .day, thirsty: thirsty && e.contains(.battery), hot: hot && e.contains(.heat),
              crowded: crowded && e.contains(.disk), webs: e.contains(.webs) ? webs : 0)
    }
}
