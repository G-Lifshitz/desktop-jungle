import AppKit
import ApplicationServices
import SwiftUI

/// What the welcome window shows, and what its buttons do.
final class WelcomeModel: ObservableObject {
    enum Access { case unknown, asking, granted, denied }

    @Published private(set) var desktop = Access.unknown
    @Published private(set) var accessibility: Bool
    @Published private(set) var opensAtLogin = LoginItem.isOn
    /// Whether clicks on the ground go to the app.
    @Published var plays: Bool { didSet { onPlays(plays) } }
    @Published var preview = false { didSet { onPreview(preview) } }

    private let folder: URL
    private let isTrusted: () -> Bool
    private let onAccessChange: () -> Void
    private let onPreview: (Bool) -> Void, onPlays: (Bool) -> Void

    init(folder: URL, isTrusted: @escaping () -> Bool = AXIsProcessTrusted,
         onAccessChange: @escaping () -> Void, onPreview: @escaping (Bool) -> Void, plays: Bool = true, onPlays: @escaping (Bool) -> Void = { _ in }) {
        self.folder = folder
        self.isTrusted = isTrusted
        accessibility = isTrusted()
        self.onAccessChange = onAccessChange
        self.onPreview = onPreview
        self.plays = plays; self.onPlays = onPlays
        // Already set up, so reading the desktop won't surprise anyone with a question.
        if accessibility { askForDesktop() }
    }

    var ready: Bool { desktop == .granted && accessibility }

    /// macOS asks the first time the folder is read, and that read waits for the answer.
    func askForDesktop() {
        if desktop == .denied { openPrivacySettings("Privacy_FilesAndFolders") }
        desktop = .asking
        let folder = folder
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let readable = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) != nil
            DispatchQueue.main.async {
                guard let self else { return }
                self.desktop = readable ? .granted : .denied
                if readable { self.onAccessChange() }
            }
        }
    }

    func askForAccessibility() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    func setOpensAtLogin(_ on: Bool) {
        LoginItem.set(on)
        opensAtLogin = LoginItem.isOn
    }

    /// macOS doesn't say when a permission is given, so this runs while the window is open.
    func check() {
        let trusted = isTrusted()
        if trusted != accessibility {
            accessibility = trusted
            // Otherwise reading the desktop would ask before its button was clicked.
            if desktop == .granted { onAccessChange() }
        }
        if opensAtLogin != LoginItem.isOn { opensAtLogin = LoginItem.isOn }
    }

    private func openPrivacySettings(_ pane: String) {
        URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)").map { _ = NSWorkspace.shared.open($0) }
    }
}

struct WelcomeView: View {
    @ObservedObject var model: WelcomeModel
    let done: () -> Void
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 20) {
            VStack(spacing: 6) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 112, height: 112)
                Text("Welcome to Kudzu").font(.title.bold())
                Text("Files you ignore get overgrown. Open, move or delete one and it blooms. The rest of your desktop is a scenery with animals: jungle, forest, winter and more.")
                    .foregroundStyle(.secondary).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: 16) {
                step("folder", "Desktop folder", desktopText, granted: model.desktop == .granted) {
                    Button(model.desktop == .denied ? "Open Settings…" : "Allow…", action: model.askForDesktop)
                        .disabled(model.desktop == .asking)
                }
                Divider()
                step("accessibility", "Accessibility", "To see where each icon is, so plants grow in the right place.", granted: model.accessibility) {
                    Button("Allow…", action: model.askForAccessibility)
                }
                Divider()
                row("power", "Open at login", LoginItem.isInstalled ? "So it's always there." : "Move the app to your Applications folder first.") {
                    Toggle("Open at login", isOn: Binding(get: { model.opensAtLogin }, set: model.setOpensAtLogin))
                        .labelsHidden().toggleStyle(.switch).disabled(!LoginItem.isInstalled && !model.opensAtLogin)
                }
                Divider()
                row("hand.tap", "Click the ground", "Plant things along the bottom of the desktop. Clicks there won't go to Finder, but icons work as usual.") {
                    Toggle("Click the ground", isOn: $model.plays).labelsHidden().toggleStyle(.switch)
                }
                Divider()
                row("leaf", "Preview", "Pretend every file is old, until you close this window.") {
                    Toggle("Preview", isOn: $model.preview).labelsHidden().toggleStyle(.switch).disabled(!model.ready)
                }
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 12).fill(.quaternary.opacity(0.5)))
            Text("It never changes your files, and nothing leaves your Mac.\nYou'll find it under 🌿 in the menu bar.")
                .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: done) { Text(model.ready ? "Let It Grow" : "Finish Later").frame(minWidth: 120) }
                .controlSize(.large).keyboardShortcut(.defaultAction)
        }
        .padding(28).frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
        .ignoresSafeArea()
        .onReceive(timer) { _ in model.check() }
    }

    private var desktopText: String {
        model.desktop == .denied
            ? "Turn on Desktop Folder for Kudzu in System Settings, then try again."
            : "To see how long files have been ignored."
    }

    private func step(_ symbol: String, _ title: String, _ text: String, granted: Bool, @ViewBuilder button: () -> some View) -> some View {
        row(symbol, title, text) {
            if granted {
                Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
            } else {
                button()
            }
        }
    }

    private func row(_ symbol: String, _ title: String, _ text: String, @ViewBuilder control: () -> some View) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.title2).foregroundStyle(.green).frame(width: 28).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(text).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            control()
        }
    }
}

/// The window itself. Closing it any way counts as finished.
final class WelcomeWindow: NSWindow, NSWindowDelegate {
    private let onClose: () -> Void

    init(model: WelcomeModel, onClose: @escaping () -> Void) {
        self.onClose = onClose
        super.init(contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        title = "Welcome to Kudzu"
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isReleasedWhenClosed = false
        delegate = self
        let host = NSHostingController(rootView: WelcomeView(model: model) { [weak self] in self?.close() })
        host.sizingOptions = .preferredContentSize  // the window grows if the text does
        contentViewController = host
        setContentSize(host.view.fittingSize)
        center()
    }

    func windowWillClose(_ notification: Notification) { onClose() }
}
