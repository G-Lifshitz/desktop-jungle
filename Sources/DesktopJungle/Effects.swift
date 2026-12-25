import Foundation

/// Everything the app draws or does, each with its own switch. The raw values are
/// saved, so they stay as they are.
enum Effect: String, CaseIterable {
    case growth, bloom, peeks
    case hills, props, toppings, volcano, drift, fireflies, butterflies, fish, roller
    case plant, shake, brush
    case settle, land, run
    case light, darkness, moon, owl, sleeper, glow, battery, heat, disk, party, webs

    enum Group: String, CaseIterable {
        case files = "group.files", desktop = "group.desktop", ground = "group.ground", windows = "group.windows", mac = "group.mac"

        var title: String {
            switch self {
            case .files: return "Files you ignore"
            case .desktop: return "On the desktop"
            case .ground: return "Play with the ground"
            case .windows: return "On open windows"
            case .mac: return "Your Mac changes the world"
            }
        }
        var effects: [Effect] { Effect.allCases.filter { $0.group == self } }
    }

    var group: Group {
        switch self {
        case .growth, .bloom, .peeks: return .files
        case .hills, .props, .toppings, .volcano, .drift, .fireflies, .butterflies, .fish, .roller: return .desktop
        case .plant, .shake, .brush: return .ground
        case .settle, .land, .run: return .windows
        case .light, .darkness, .moon, .owl, .sleeper, .glow, .battery, .heat, .disk, .party, .webs: return .mac
        }
    }

    var title: String {
        switch self {
        case .growth: return "Old files get overgrown"
        case .bloom: return "They bloom when you deal with them"
        case .peeks: return "Animals live in the oldest ones"
        case .hills: return "The ground"
        case .props: return "Trees, cacti, coral and the snowman"
        case .toppings: return "Snow, leaves and petals on icons"
        case .volcano: return "The jungle's volcano"
        case .drift: return "Falling snow, leaves and petals, and bubbles"
        case .fireflies: return "Fireflies in the evening"
        case .butterflies: return "Butterflies by day"
        case .fish: return "Passing fish"
        case .roller: return "The tumbleweed and the beach ball"
        case .plant: return "Click to plant and pick"
        case .shake: return "Click to shake, kick and wake things"
        case .brush: return "Things sway as you brush past"
        case .settle: return "Snow, leaves and sand pile up"
        case .land: return "Bits fall onto them"
        case .run: return "Animals run along the top"
        case .light: return "Dawn, day, dusk and night"
        case .darkness: return "Night and dusk color the whole desktop"
        case .moon: return "The moon and stars"
        case .owl: return "The owl"
        case .sleeper: return "A sleeping animal"
        case .glow: return "Glowing mushrooms and jellyfish"
        case .battery: return "Wilts when the battery is low"
        case .heat: return "Reacts when your Mac is hot or busy"
        case .disk: return "Gets crowded when the disk is nearly full"
        case .party: return "A party when you're back from a long break"
        case .webs: return "Cobwebs after days without a restart"
        }
    }

    /// What has to be on for this one to make sense.
    var needs: [Effect] {
        switch self {
        case .bloom, .peeks: return [.growth]
        case .props, .volcano, .roller, .plant, .shake, .brush, .disk, .party: return [.hills]
        case .fireflies, .darkness, .moon: return [.light]
        case .owl: return [.light, .props]
        case .sleeper, .glow: return [.light, .hills]
        default: return []
        }
    }
}

typealias Effects = Set<Effect>

extension Effects {
    static let all = Effects(Effect.allCases)
    func has(_ g: Effect.Group) -> Bool { contains { $0.group == g } }
}

/// What the user switched off. New effects start switched on. A group's own switch
/// leaves the choices inside it as they were.
struct Switches: Equatable {
    var off: Set<String> = []
    subscript(_ e: Effect) -> Bool { get { !off.contains(e.rawValue) } set { set(e.rawValue, newValue) } }
    subscript(_ g: Effect.Group) -> Bool { get { !off.contains(g.rawValue) } set { set(g.rawValue, newValue) } }
    private mutating func set(_ key: String, _ on: Bool) { if on { off.remove(key) } else { off.insert(key) } }

    func isOn(_ e: Effect) -> Bool { self[e] && self[e.group] && e.needs.allSatisfy(isOn) }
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
