import AppKit
import SwiftUI

/// A separate, passive window for reviewing the interface without querying a host.
@MainActor
final class SampleMenu: NSObject, NSWindowDelegate {
    private var window: NSWindow?

    func run(store: PreviewStore) {
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        let panel = NSWindow(contentRect: .zero, styleMask: [.titled, .closable],
                             backing: .buffered, defer: false)
        window = panel
        panel.delegate = self
        panel.isReleasedWhenClosed = false
        panel.title = "Dev Previews · Read-only sample"
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.backgroundColor = NSColor(red: 0.05, green: 0.09, blue: 0.13, alpha: 1)
        let view = NSHostingView(rootView: PreviewMenu(store: store, heightChanged: { _ in })
            .disabled(true).allowsHitTesting(false).padding(16))
        panel.contentView = view
        panel.setContentSize(view.fittingSize)
        panel.center()
        panel.makeKeyAndOrderFront(nil)
        app.activate(ignoringOtherApps: true)
        app.run()
    }

    func windowWillClose(_ notification: Notification) {
        NSApplication.shared.terminate(nil)
    }
}
