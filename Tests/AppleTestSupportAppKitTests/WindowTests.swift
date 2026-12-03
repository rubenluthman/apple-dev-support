import AppKit
import AppleTestSupport
import AppleTestSupportAppKit
import Testing

final class WindowBox: @unchecked Sendable {  // test-only: touched on the main actor
    var windows: [NSWindow] = []
}

private struct Boom: Error {}

private final class WeakWindow: @unchecked Sendable {  // test-only: touched on the main actor
    weak var window: NSWindow?
}

@Suite("TestWindow")
@MainActor
struct TestWindowTests {
    @Test("a window is kept alive on close, ignores the mouse and lies inside the main screen")
    func windowProperties() throws {
        let window = TestWindow.make(contentRect: NSRect(x: -5000, y: -5000, width: 90_000, height: 90_000))
        defer { window.close() }
        let visible = try #require(NSScreen.main?.visibleFrame)
        #expect(window.isReleasedWhenClosed == false)
        #expect(window.ignoresMouseEvents)
        #expect(visible.contains(window.frame))
    }

    @Test("fitIntoScreen clamps a window placed past the top-right edge back inside the visible frame")
    func clampsTopRight() throws {
        let visible = try #require(NSScreen.main?.visibleFrame)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 200, height: 150), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        // AppKit constrains the frame given at init, so place the window afterward.
        window.setFrameOrigin(NSPoint(x: visible.maxX + 500, y: visible.maxY + 500))
        #expect(visible.contains(window.frame) == false)
        TestWindow.fitIntoScreen(window)
        #expect(visible.contains(window.frame))
        #expect(window.frame.maxX == visible.maxX)
        #expect(window.frame.maxY == visible.maxY)
    }
}

@Suite("WindowScope")
@MainActor
struct WindowScopeTests {
    @Test("closes the windows a test made, and leaves others alone")
    func closesOwnWindowsOnly() async throws {
        let outside = TestWindow.make()
        outside.orderFront(nil)
        defer { outside.close() }
        let box = WindowBox()
        try await WindowScope.run {
            await MainActor.run {
                let window = TestWindow.make()
                window.orderFront(nil)
                box.windows.append(window)
                #expect(window.isVisible)
            }
        }
        #expect(box.windows.count == 1)
        #expect(box.windows[0].isVisible == false)
        #expect(outside.isVisible)
    }

    @Test("closes the windows also when the test throws")
    func closesWhenThrowing() async {
        let box = WindowBox()
        await #expect(throws: Boom.self) {
            try await WindowScope.run {
                await MainActor.run {
                    let window = TestWindow.make()
                    window.orderFront(nil)
                    box.windows.append(window)
                }
                throw Boom()
            }
        }
        #expect(box.windows.count == 1)
        #expect(box.windows[0].isVisible == false)
    }

    @Test("a window is freed after its scope ends", arguments: [false, true])
    func freesWindow(orderedIn: Bool) async throws {
        let box = WeakWindow()
        try await WindowScope.run {
            await MainActor.run {
                let window = TestWindow.make()
                if orderedIn { window.orderFront(nil) }
                box.window = window
            }
        }
        await drainMainQueue()
        #expect(await waitUntil(timeout: 5) { box.window == nil })
    }

    @Test("a window with a first-responder text view is freed after its scope ends", arguments: [false, true])
    func freesWindowWithFirstResponder(orderedIn: Bool) async throws {
        let box = WeakWindow()
        try await WindowScope.run {
            await MainActor.run {
                let window = TestWindow.make()
                let textView = NSTextView(frame: NSRect(x: 0, y: 0, width: 200, height: 100))
                window.contentView = textView
                if orderedIn { window.makeKeyAndOrderFront(nil) }
                #expect(window.makeFirstResponder(textView))
                textView.insertText("a", replacementRange: textView.selectedRange())
                box.window = window
            }
        }
        await drainMainQueue()
        #expect(await waitUntil(timeout: 5) { box.window == nil })
    }

    @Test("forget removes a window from the bag, so scope end does not close it")
    func forgetKeepsWindowOpen() async throws {
        let box = WindowBox()
        try await WindowScope.run {
            await MainActor.run {
                let window = TestWindow.make()
                window.orderFront(nil)
                WindowBag.current?.forget(window)
                box.windows.append(window)
            }
        }
        #expect(box.windows[0].isVisible)
        box.windows[0].close()
    }

    @Test("without a scope, make works and nothing tracks the window")
    func noScope() {
        #expect(WindowBag.current == nil)
        let window = TestWindow.make()
        window.close()
    }
}

/// Records the windows made by tests in `ScopeTraitTests`, so a later test can see they were closed.
@MainActor
private enum ScopeLog {
    static var windows: [NSWindow] = []
}

/// The trait applied for real, not through `WindowScope.run`.
///
/// A test cannot look at its own scope's end, so the tests are serialized and each one checks the windows that
/// earlier tests of the suite left in `ScopeLog`. Swift Testing does not promise an order, so the tests are
/// identical: whichever runs second or third checks the others. The first has nothing to check, which is why
/// it also asserts that a bag is current, so the trait's presence is proven in every test.
@Suite("WindowScope trait", .windowScope, .serialized)
@MainActor
struct WindowScopeTraitTests {
    private func runOne() {
        #expect(WindowBag.current != nil)
        for earlier in ScopeLog.windows { #expect(earlier.isVisible == false) }
        let window = TestWindow.make()
        window.orderFront(nil)
        #expect(window.isVisible)
        #expect(WindowBag.current?.allWindows.contains { $0 === window } == true)
        ScopeLog.windows.append(window)
    }

    @Test func first() { runOne() }
    @Test func second() { runOne() }
    @Test func third() { runOne() }
}
