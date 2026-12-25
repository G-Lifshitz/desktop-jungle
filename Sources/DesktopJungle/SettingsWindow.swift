import SwiftUI

struct SettingsView: View {
    enum Tab { case scenery, effects }
    @ObservedObject var settings: Settings
    @State var tab = Tab.scenery
    @State private var opensAtLogin = LoginItem.isOn
    private let columns = [GridItem](repeating: GridItem(.fixed(136), spacing: 14), count: 5)

    var body: some View {
        TabView(selection: $tab) {
            sceneries.tabItem { Text("Scenery") }.tag(Tab.scenery)
            effects.tabItem { Text("Effects") }.tag(Tab.effects)
        }
        .padding(16).frame(width: 816).fixedSize(horizontal: false, vertical: true)
    }

    private var effects: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 32) {
                VStack(alignment: .leading, spacing: 18) { switches(.files); switches(.desktop); switches(.windows) }.frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 18) { switches(.mac); switches(.ground) }.frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack {
                Button("Turn Everything On") { settings.switches = Switches() }.disabled(settings.switches.off.isEmpty)
                Button("Turn Everything Off") { settings.switches.off.formUnion(Effect.allCases.map(\.rawValue)) }.disabled(Effect.allCases.allSatisfy { !settings.switches[$0] })
            }
        }
        .padding(20).frame(maxHeight: .infinity, alignment: .top)
    }

    /// A switch for the group, and one for everything in it.
    private func switches(_ g: Effect.Group) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Toggle(isOn: $settings.switches[g]) { Text(g.title).font(.headline) }
            ForEach(g.effects, id: \.self) { e in
                let missing = settings.switches.missing(e)
                Toggle(e.title, isOn: $settings.switches[e])
                    .disabled(!settings.switches[g] || missing != nil)
                    .help(missing.map { "Needs “\($0.title)”" } ?? "")
                    .padding(.leading, 20)
            }
        }
    }

    private var sceneries: some View {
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
            Toggle("Open at login", isOn: Binding(get: { opensAtLogin }, set: { LoginItem.set($0); opensAtLogin = LoginItem.isOn }))
                .disabled(!LoginItem.isInstalled && !opensAtLogin)
                .help(LoginItem.isInstalled ? "" : "Move Desktop Jungle to your Applications folder first")
        }
        .padding(20).frame(maxHeight: .infinity, alignment: .top)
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
    init(settings: Settings, tab: SettingsView.Tab = .scenery) {
        super.init(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "Desktop Jungle Settings"
        isReleasedWhenClosed = false
        let host = NSHostingController(rootView: SettingsView(settings: settings, tab: tab))
        contentViewController = host
        setContentSize(host.view.fittingSize)
        center()
    }
}
