import Foundation

/// What the user picks. The raw values are saved, so they stay as they are.
enum Scenery: String, CaseIterable {
    case jungle, forest, desert, ocean
    case winter = "snow"
    case spring, summer, autumn, seasonal

    static let places: [Scenery] = [.jungle, .forest, .desert, .ocean]
    static let seasons: [Scenery] = [.winter, .spring, .summer, .autumn, .seasonal]

    var title: String { self == .seasonal ? "Automatic" : "\(self)".capitalized }

    func scene(on date: Date = Date(), south: Bool = Scenery.isSouthern) -> Scene {
        switch self {
        case .jungle: return .jungle
        case .forest: return .forest
        case .desert: return .desert
        case .ocean: return .ocean
        case .winter: return .snow
        case .spring: return .spring
        case .summer: return .summer
        case .autumn: return .autumn
        case .seasonal:
            let month = Calendar(identifier: .gregorian).component(.month, from: date)
            // December starts winter in the north and summer in the south.
            let quarter = (month % 12 / 3 + (south ? 2 : 0)) % 4
            return [Scene.snow, .spring, .summer, .autumn][quarter]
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
    case jungle, forest, desert, snow, ocean, spring, summer, autumn

    /// The animal that lives in files ignored for three months, and runs along windows.
    var visitor: String {
        switch self {
        case .desert: return "Meerkat"
        case .ocean, .summer: return "Crab"
        case .snow: return "Penguin"
        case .spring: return "Rabbit"
        case .jungle: return "Monkey"
        case .forest, .autumn: return "Squirrel"
        }
    }

    /// What stands on the ground and can be shaken.
    var shakes: String {
        switch self {
        case .jungle: return "leaves"
        case .forest: return "pines"
        case .desert: return "cacti"
        case .snow: return "snowman"
        case .ocean: return "coral"
        case .spring: return "flowers"
        case .summer: return "palm"
        case .autumn: return "pumpkins"
        }
    }

    /// These put a little something on every file, not only neglected ones.
    var dressesFreshFiles: Bool { [.desert, .ocean, .summer].contains(self) }
}
