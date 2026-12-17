import AppKit
import OSLog
import SwiftUI

@MainActor
final class MenuPanel {
    private final class FloatingPanel: NSPanel {
        override var canBecomeKey: Bool { true }
    }

    private let log = Logger(subsystem: "local.devpreviews.mac.menu", category: "panel")
    private let panel = FloatingPanel(
        contentRect: .zero,
        styleMask: [.borderless, .nonactivatingPanel],
        backing: .buffered,
        defer: false
    )
    private let store: PreviewStore
    private var refreshTask: Task<Void, Never>?
    private weak var anchorButton: NSStatusBarButton?
    private var outsideClickMonitor: Any?
    private var escapeMonitor: Any?

    var isVisible: Bool { panel.isVisible }

    init(store: PreviewStore) {
        self.store = store
        panel.title = "Dev Previews"
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .transient]
        panel.contentViewController = NSHostingController(rootView: PreviewMenu(store: store) { [weak self] height in
            if self?.isVisible == true { self?.place(height: height) }
        })
    }

    func show(relativeTo button: NSStatusBarButton) {
        anchorButton = button
        guard let content = panel.contentView else { return }
        content.layoutSubtreeIfNeeded()
        guard place(height: content.fittingSize.height) else {
            log.error("The menu bar anchor is unavailable.")
            return
        }
        panel.makeKeyAndOrderFront(nil)
        log.info("Opened the menu panel.")
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(4)) }
                catch { return }
                self?.store.refreshStatus()
            }
        }
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.hide()
        }
        escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.window === self?.panel, event.keyCode == 53 {
                self?.hide()
                return nil
            }
            return event
        }
    }

    func hide() {
        refreshTask?.cancel()
        refreshTask = nil
        panel.orderOut(nil)
        if let outsideClickMonitor { NSEvent.removeMonitor(outsideClickMonitor) }
        if let escapeMonitor { NSEvent.removeMonitor(escapeMonitor) }
        outsideClickMonitor = nil
        escapeMonitor = nil
    }

    @discardableResult
    private func place(height: CGFloat) -> Bool {
        guard let button = anchorButton, let window = button.window else { return false }
        let anchor = window.convertToScreen(button.convert(button.bounds, to: nil))
        let anchorCenter = NSPoint(x: anchor.midX, y: anchor.midY)
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(anchorCenter) })
                  ?? window.screen ?? NSScreen.main else { return false }
        let visible = screen.visibleFrame
        let width = PreviewMenu.width
        let height = max(95, ceil(height))
        let minX = visible.minX + 8
        let maxX = max(minX, visible.maxX - width - 8)
        let x = min(max(anchor.midX - width / 2, minX), maxX)
        let top = visible.maxY - 5
        let frame = NSRect(x: round(x), y: round(top) - height, width: width, height: height)
        if panel.frame != frame {
            panel.setFrame(frame, display: true)
            let gap = visible.maxY - panel.frame.maxY
            log.info("Menu bar gap: \(gap, privacy: .public) pt")
        }
        return true
    }
}
