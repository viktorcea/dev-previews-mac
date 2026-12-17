import AppKit

@MainActor
enum PreviewArtwork {
    static let glyph: NSImage = {
        let image = Bundle.main.url(forResource: "MenuGlyph", withExtension: "pdf")
            .flatMap(NSImage.init(contentsOf:))
            ?? NSImage(systemSymbolName: "arrow.right.to.line", accessibilityDescription: nil)
            ?? NSImage(size: NSSize(width: 18, height: 18))
        image.size = NSSize(width: 18, height: 18)
        image.isTemplate = true
        return image
    }()
}

@MainActor
final class PreviewStatusBadge: NSView {
    override func draw(_ dirtyRect: NSRect) {
        NSColor.systemGreen.setFill()
        let dot = NSRect(x: bounds.midX - 7.75, y: bounds.midY + 4,
                         width: 3.5, height: 3.5)
        NSBezierPath(ovalIn: dot).fill()
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
