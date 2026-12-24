import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: Settings
    @State private var opensAtLogin = LoginItem.isOn
    private let columns = [GridItem](repeating: GridItem(.fixed(136), spacing: 14), count: 5)

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            group("Places", Scenery.places)
            group("Seasons", Scenery.seasons)
            VStack(alignment: .leading, spacing: 10) {
                Text("Style").font(.headline)
                Picker("Style", selection: $settings.style) {
                    ForEach(ArtStyle.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented).labelsHidden()
            }
            VStack(alignment: .leading, spacing: 10) {
                Toggle("Play with the ground: click to plant or pick, shake the \(settings.scenery.scene().shakes), brush past", isOn: $settings.ground)
                Toggle("Play on open windows: things land on them, and the \(settings.scenery.scene().visitor.lowercased()) runs along the top", isOn: $settings.windows)
                Toggle("\(settings.scenery.scene().visitor) visits to files ignored for three months", isOn: $settings.visitors)
                Toggle("Open at login", isOn: Binding(get: { opensAtLogin }, set: { LoginItem.set($0); opensAtLogin = LoginItem.isOn }))
                    .disabled(!LoginItem.isInstalled && !opensAtLogin)
                    .help(LoginItem.isInstalled ? "" : "Move Desktop Jungle to your Applications folder first")
            }
        }
        .padding(24).frame(width: 784).fixedSize(horizontal: false, vertical: true)
    }

    private func group(_ title: String, _ list: [Scenery]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            LazyVGrid(columns: columns, alignment: .leading, spacing: 14) {
                ForEach(list, id: \.self) { s in
                    card(s.title, s == .seasonal ? season : nil, picked: settings.scenery == s, picture: picture(s)) { settings.scenery = s }
                }
            }
        }
    }

    private var season: String { Scenery.seasonal.scene() == .snow ? "winter" : Scenery.seasonal.scene().rawValue }

    private func picture(_ s: Scenery) -> NSImage {
        let w = 172.0, h = 112.0, size = NSSize(width: w, height: h)
        func one(_ scene: Scene) -> NSImage? { BackdropPainter.preview(scene, style: settings.style, width: w, height: h, scale: 2).map { NSImage(cgImage: $0, size: size) } }
        guard s == .seasonal else { return one(s.scene()) ?? NSImage() }
        // A slice of every season.
        let slices = [Scene.snow, .spring, .summer, .autumn].compactMap(one)
        return NSImage(size: size, flipped: false) { _ in
            for (i, p) in slices.enumerated() {
                let part = NSRect(x: w / 4 * Double(i), y: 0, width: w / 4, height: h)
                p.draw(in: part, from: NSRect(x: w * 0.1, y: 0, width: w / 4, height: h), operation: .copy, fraction: 1)
            }
            return true
        }
    }

    private func card(_ title: String, _ note: String?, picked: Bool, picture: NSImage, pick: @escaping () -> Void) -> some View {
        Button(action: pick) {
            VStack(alignment: .leading, spacing: 6) {
                Image(nsImage: picture).resizable().aspectRatio(172 / 112, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(picked ? Color.accentColor : .primary.opacity(0.12), lineWidth: picked ? 3 : 1))
                HStack(spacing: 5) {
                    Text(title).fontWeight(picked ? .semibold : .regular)
                    if let note { Text(note).foregroundStyle(.secondary) }
                    Spacer(minLength: 0)
                    if picked { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accentColor) }
                }
                .font(.callout)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title).accessibilityAddTraits(picked ? .isSelected : [])
    }
}

final class SettingsWindow: NSWindow {
    init(settings: Settings) {
        super.init(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "Desktop Jungle Settings"
        isReleasedWhenClosed = false
        let host = NSHostingController(rootView: SettingsView(settings: settings))
        contentViewController = host
        setContentSize(host.view.fittingSize)
        center()
    }
}
