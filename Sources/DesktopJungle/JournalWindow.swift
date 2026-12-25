import SwiftUI

/// What has been found so far, and the outlines of what hasn't.
final class JournalWindow: NSWindow {
    init(journal: Journal, settings: Settings) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 520, height: 640), styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        title = "Journal"
        let host = NSHostingController(rootView: JournalPage(journal: journal, settings: settings))
        host.sizingOptions = []
        contentViewController = host
        contentMinSize = NSSize(width: 460, height: 360)
        setContentSize(NSSize(width: 520, height: 640))
        center()
    }
}

struct JournalPage: View {
    @ObservedObject var journal: Journal
    @ObservedObject var settings: Settings
    /// The one you're in comes first.
    private var scenes: [Scene] {
        let now = settings.scenery.scene(), order: [Scene] = [.jungle, .forest, .desert, .ocean, .snow, .spring, .summer, .autumn]
        return [now] + order.filter { $0 != now }
    }

    var body: some View {
        Form {
            Section {
                LabeledContent("Found", value: "\(journal.found.count) of \(Find.allCases.count)")
                Text(settings.effects.contains(.finds) ? "Now and then something rare turns up on the ground. Click it to add it here." : "Rare finds are switched off in Settings, under Interaction.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            ForEach(scenes, id: \.self) { scene in
                Section(scene.title) {
                    HStack(alignment: .top, spacing: 12) { ForEach(Find.all(in: scene), id: \.self, content: entry) }.padding(.vertical, 4)
                }
            }
        }
        .formStyle(.grouped)
    }

    private func entry(_ find: Find) -> some View {
        let date = journal.found[find]
        return VStack(spacing: 3) {
            Image(nsImage: Self.picture(find, settings.style, known: date != nil)).opacity(date == nil ? 0.45 : 1)
            Text(date == nil ? "Not found yet" : find.name).fontWeight(date == nil ? .regular : .medium).foregroundStyle(date == nil ? .secondary : .primary)
                .multilineTextAlignment(.center)
            if let date { Text(date, format: .dateTime.day().month().year()).font(.caption).foregroundStyle(.secondary) }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private static func picture(_ find: Find, _ style: ArtStyle, known: Bool) -> NSImage {
        let image = known ? FindPainter.picture(find, style: style, scale: 2) : FindPainter.silhouette(find, style: style, scale: 2)
        return image.map { NSImage(cgImage: $0, size: FindPainter.size) } ?? NSImage()
    }
}
