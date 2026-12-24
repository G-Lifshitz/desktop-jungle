import Foundation

/// The user's choices. Saved as soon as they change.
final class Settings: ObservableObject {
    @Published var scenery: Scenery { didSet { save(scenery.rawValue, "scenery") } }
    @Published var style: ArtStyle { didSet { save(style.rawValue, "artStyle") } }
    @Published var visitors: Bool { didSet { save(visitors, "squirrels") } }
    var onChange: () -> Void = {}
    private let store: UserDefaults

    init(store: UserDefaults = .standard) {
        self.store = store
        scenery = Scenery(rawValue: store.string(forKey: "scenery") ?? "") ?? .jungle
        style = ArtStyle(rawValue: store.string(forKey: "artStyle") ?? "") ?? .botanical
        visitors = store.object(forKey: "squirrels") as? Bool ?? true
    }

    private func save(_ value: Any, _ key: String) { store.set(value, forKey: key); onChange() }
}
