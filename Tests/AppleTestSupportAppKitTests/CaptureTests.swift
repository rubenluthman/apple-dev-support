import AppKit
import AppleTestSupport
import AppleTestSupportAppKit
import Testing

/// Fills with the window background and draws ink only once `drawsInk` is set.
private final class LateView: NSView {
    var drawsInk = false

    override func draw(_ dirtyRect: NSRect) {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            NSColor.windowBackgroundColor.setFill()
            bounds.fill()
            if drawsInk {
                NSColor.labelColor.setFill()
                NSRect(x: 10, y: 10, width: 30, height: 20).fill()
            }
        }
    }
}

/// Draws a different shade each time, so no two captures match.
private final class FlickerView: NSView {
    var n = 0
    override func draw(_ dirtyRect: NSRect) {
        n += 1
        NSColor(white: CGFloat(n % 2) * 0.5 + 0.2, alpha: 1).setFill()
        bounds.fill()
        NSColor.red.setFill()
        NSRect(x: 5, y: 5, width: 10, height: 10).fill()
    }
}

@Suite("Capture", .windowScope)
@MainActor
struct CaptureTests {
    nonisolated private static let looks: [NSAppearance.Name] = [.aqua, .darkAqua]
    private let size = NSRect(x: 0, y: 0, width: 80, height: 60)

    @Test("a view that draws late is waited for, not shot blank")
    func waitsForLateDraw() async throws {
        let view = LateView(frame: size)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 300_000_000)
            view.drawsInk = true
            view.needsDisplay = true
        }
        let frame = try await Capture.frame(of: view, appearance: .aqua, timeout: 5)
        #expect(frame.inkPixelCount > 0)
    }

    @Test("the wait fails fast with a clear message when no display pass can finish")
    func timesOut() async {
        let view = LateView(frame: size)
        view.drawsInk = true
        let started = ContinuousClock.now
        await #expect(throws: CaptureFailure.noDisplayPass(seconds: 0)) {
            _ = try await Capture.frame(of: view, timeout: 0)
        }
        #expect(ContinuousClock.now - started < .seconds(2))
    }

    @Test("a blank view is refused in Light and Dark", arguments: looks)
    func refusesBlank(name: NSAppearance.Name) async {
        let view = LateView(frame: size)
        let error = await #expect(throws: CaptureFailure.self) {
            _ = try await Capture.frame(of: view, appearance: name, timeout: 2)
        }
        guard case .blank = error else { Issue.record("expected .blank, got \(String(describing: error))"); return }
    }

    @Test("a view with ink is returned in Light and Dark, with the look's own background", arguments: looks)
    func returnsDrawn(name: NSAppearance.Name) async throws {
        let view = LateView(frame: size)
        view.drawsInk = true
        let frame = try await Capture.frame(of: view, appearance: name, timeout: 5)
        let scale = frame.pixelsWide / 80
        #expect(frame.inkPixelCount == 30 * 20 * scale * scale)
        let luma = Int(frame.background[0]) + Int(frame.background[1]) + Int(frame.background[2])
        if name == .darkAqua { #expect(luma < 3 * 128) } else { #expect(luma > 3 * 128) }
    }

    @Test("a still view is returned on the first matching pair")
    func stableFirstMatch() async throws {
        let view = LateView(frame: size)
        view.drawsInk = true
        let frame = try await Capture.frame(of: view, timeout: 5)
        #expect(frame.attempts == 1)
    }

    @Test("a view that keeps changing is refused")
    func refusesUnstable() async {
        let view = FlickerView(frame: size)
        let error = await #expect(throws: CaptureFailure.self) {
            _ = try await Capture.frame(of: view, timeout: 2)
        }
        guard case .unstable = error else { Issue.record("expected .unstable, got \(String(describing: error))"); return }
    }

    @Test("a rect captures only that part, and the PNG and attachment work")
    func rectAndOutput() async throws {
        let view = LateView(frame: size)
        view.drawsInk = true
        let frame = try await Capture.frame(of: view, rect: NSRect(x: 0, y: 0, width: 40, height: 30), timeout: 5)
        let whole = try await Capture.frame(of: view, timeout: 5)
        #expect(frame.pixelsWide * 2 == whole.pixelsWide)
        #expect(frame.pixelsHigh * 2 == whole.pixelsHigh)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("capture-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: url) }
        try frame.write(to: url)
        #expect(NSImage(contentsOf: url) != nil)
        try frame.attach(named: "rect")
    }

    @Test("a view in a window is captured")
    func inWindow() async throws {
        let window = TestWindow.make(contentRect: NSRect(x: 0, y: 0, width: 120, height: 90))
        let view = LateView(frame: NSRect(x: 0, y: 0, width: 120, height: 90))
        view.drawsInk = true
        window.contentView = view
        let frame = try await Capture.frame(of: view, appearance: .darkAqua, timeout: 5)
        #expect(frame.inkPixelCount > 0)
    }
}
