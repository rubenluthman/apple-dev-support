import AppKit
import AppleTestSupportAppKit
import Testing

/// Fills with the window background of its effective appearance and optionally draws a patch of ink.
private final class CanvasView: NSView {
    var inkRect: NSRect?

    override func draw(_ dirtyRect: NSRect) {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            NSColor.windowBackgroundColor.setFill()
            bounds.fill()
            if let inkRect {
                NSColor.labelColor.setFill()
                inkRect.fill()
            }
        }
    }
}

@Suite("PixelProbe")
@MainActor
struct PixelProbeTests {
    nonisolated private static let appearances: [NSAppearance.Name] = [.aqua, .darkAqua]

    @Test("a blank canvas counts 0 in Light and Dark", arguments: appearances)
    func blankCanvas(name: NSAppearance.Name) throws {
        let view = CanvasView(frame: NSRect(x: 0, y: 0, width: 80, height: 60))
        view.appearance = NSAppearance(named: name)
        let count = try #require(PixelProbe.inkPixelCount(in: view, rect: view.bounds))
        #expect(count == 0)
    }

    @Test("drawn ink counts in Light and Dark", arguments: appearances)
    func inkCounts(name: NSAppearance.Name) throws {
        let view = CanvasView(frame: NSRect(x: 0, y: 0, width: 80, height: 60))
        view.appearance = NSAppearance(named: name)
        view.inkRect = NSRect(x: 10, y: 10, width: 20, height: 20)
        let count = try #require(PixelProbe.inkPixelCount(in: view, rect: view.bounds))
        #expect(count > 0)
    }
}
