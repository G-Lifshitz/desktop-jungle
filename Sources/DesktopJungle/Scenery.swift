import Foundation

/// What the user picks.
enum Scenery: String, CaseIterable {
    case jungle, desert, snow, ocean, seasonal

    var title: String { rawValue.capitalized }

    func scene(on date: Date = Date(), south: Bool = Scenery.isSouthern) -> Scene {
        switch self {
        case .jungle: return .jungle
        case .desert: return .desert
        case .snow: return .snow
        case .ocean: return .ocean
        case .seasonal:
            let month = Calendar(identifier: .gregorian).component(.month, from: date)
            // December starts winter in the north and summer in the south.
            let quarter = (month % 12 / 3 + (south ? 2 : 0)) % 4
            return [Scene.snow, .spring, .ocean, .autumn][quarter]
        }
    }

    /// Whether this Mac's region has its winter in July.
    static var isSouthern: Bool {
        ["AR", "AU", "BO", "BR", "BW", "CL", "FJ", "LS", "MG", "MU", "MZ", "NA", "NZ", "PE", "PY", "SZ", "UY", "ZA", "ZM", "ZW"]
            .contains(Locale.current.region?.identifier ?? "")
    }
}

/// What's drawn.
enum Scene: String, CaseIterable {
    case jungle, desert, snow, ocean, spring, autumn

    /// The animal that lives in files ignored for three months.
    var visitor: String {
        switch self {
        case .desert: return "Meerkat"
        case .ocean: return "Crab"
        case .snow: return "Penguin"
        case .spring: return "Rabbit"
        default: return "Squirrel"
        }
    }

    /// These put a little something on every file, not only neglected ones.
    var dressesFreshFiles: Bool { self == .desert || self == .ocean }
}
