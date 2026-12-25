import AppKit

/// Lets the overlay take the mouse only while the pointer is on the ground or on
/// something standing there. Everywhere else, and on every icon, Finder gets it.
final class GroundPlay {
    private var windows: [OverlayWindow] = []
    private var monitor: Any?

    /// An empty list turns it off.
    func show(_ new: [OverlayWindow]) {
        for w in windows where !new.contains(w) { w.ignoresMouseEvents = true; w.overlayView.onPointer = nil }
        windows = new
        new.forEach { $0.overlayView.onPointer = { [weak self] in self?.look() } }
        if new.isEmpty {
            monitor.map(NSEvent.removeMonitor); monitor = nil
        } else if monitor == nil {
            // Sees the pointer while it's over other apps; the overlay reports the rest.
            monitor = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) { [weak self] _ in self?.look() }
        }
        look()
    }

    private func look() {
        // A drag that began elsewhere, such as a file's, stays with whoever has it.
        guard NSEvent.pressedMouseButtons == 0 else { return }
        let p = NSEvent.mouseLocation
        for w in windows {
            w.overlayView.noticed(at: p)
            let through = !w.overlayView.isPlayable(at: p)
            if w.ignoresMouseEvents != through { w.ignoresMouseEvents = through }
            if through, w.overlayView.canBrush(at: p), IconHitTest.reachesDesktop(p) { w.overlayView.passed(at: p) }
        }
    }
}
