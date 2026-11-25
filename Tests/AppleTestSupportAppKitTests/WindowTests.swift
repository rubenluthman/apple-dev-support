import AppKit
import AppleTestSupportAppKit
import Testing

final class WindowBox: @unchecked Sendable {  // test-only: touched on the main actor
    var windows: [NSWindow] = []
}

private struct Boom: Error {}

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
