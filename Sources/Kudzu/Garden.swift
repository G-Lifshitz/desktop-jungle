import CoreGraphics
import Foundation

/// What someone has planted along the ground of one display, by scenery. Kept until picked.
final class Garden {
    struct Sprout: Equatable {
        /// Part of the screen's width, and points below the hill's surface.
        let x, down: Double
        let seed: UInt32
    }
    static let most = 40
    private let store: UserDefaults?, key: String
    private var all: [String: [[Double]]]
    /// What was last cleared, in case that was a mistake.
    private var cleared: [Scene: [Sprout]] = [:]

    /// No store means it's forgotten on quitting. `before` is what an earlier version called the display.
    init(store: UserDefaults? = nil, display: String = "", before: String = "") {
        self.store = store; key = "garden \(display)"
        all = (store?.dictionary(forKey: key) ?? store?.dictionary(forKey: "garden \(before)")) as? [String: [[Double]]] ?? [:]
    }

    func clear(_ scene: Scene) {
        guard !self[scene].isEmpty else { return }
        cleared[scene] = self[scene]; self[scene] = []
    }
    func canRestore(_ scene: Scene) -> Bool { self[scene].isEmpty && cleared[scene] != nil }
    func restore(_ scene: Scene) { if canRestore(scene) { self[scene] = cleared.removeValue(forKey: scene) ?? [] } }

    subscript(scene: Scene) -> [Sprout] {
        get {
            (all[scene.rawValue] ?? []).compactMap { v in
                guard v.count == 3, v.allSatisfy(\.isFinite), let seed = UInt32(exactly: v[2]) else { return nil }
                return Sprout(x: v[0], down: v[1], seed: seed)
            }
        }
        set {
            all[scene.rawValue] = newValue.suffix(Self.most).map { [$0.x, $0.down, Double($0.seed)] }
            store?.set(all, forKey: key)
        }
    }
}
