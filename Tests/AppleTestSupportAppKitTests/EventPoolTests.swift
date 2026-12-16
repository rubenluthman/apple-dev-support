import AppKit
import Testing

@testable import AppleTestSupportAppKit

private final class Probe: NSObject {}

/// Autoreleases a probe while it handles an event, as AppKit does with the window itself.
private final class ProbeWindow: NSWindow {
    weak var probe: Probe?
    var eventCount = 0
    override func sendEvent(_ event: NSEvent) {
        eventCount += 1
        let made = Probe()
        probe = made
        _ = Unmanaged.passRetained(made).autorelease()
    }
}

@Suite("EventPool", .serialized)
@MainActor
struct EventPoolTests {
    enum Entry: CaseIterable { case testWindow, offscreenWindows, offscreenWindowsShown }

    /// Sends one event to a window inside an outer pool, as XCTest does, and says whether what the window
    /// autoreleased is still alive when the call returns.
    private func leavesObjectInOuterPool() throws -> Bool {
        let app = NSApplication.shared
        let window = ProbeWindow(contentRect: NSRect(x: 0, y: 0, width: 100, height: 100), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        let event = try #require(
            NSEvent.mouseEvent(
                with: .leftMouseUp, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 0))
        return try autoreleasepool {
            app.sendEvent(event)
            try #require(window.eventCount == 1, "the event reached the window")
            return window.probe != nil
        }
    }

    @Test("an event's autoreleased objects are freed when it has been handled", arguments: Entry.allCases)
    func freesPerEvent(entry: Entry) throws {
        EventPool.uninstall()
        defer { EventPool.install() }
        #expect(try leavesObjectInOuterPool(), "without the pool, the object stays in the caller's pool")
        switch entry {
        case .testWindow: TestWindow.make().close()
        case .offscreenWindows:
            OffscreenWindows.install(showWindowsFlag: "APPLE_TEST_SUPPORT_EVENT_POOL_TEST_FLAG")
            OffscreenWindows.uninstall()
        case .offscreenWindowsShown:
            setenv("APPLE_TEST_SUPPORT_EVENT_POOL_TEST_FLAG", "1", 1)
            defer { unsetenv("APPLE_TEST_SUPPORT_EVENT_POOL_TEST_FLAG") }
            OffscreenWindows.install(showWindowsFlag: "APPLE_TEST_SUPPORT_EVENT_POOL_TEST_FLAG")
        }
        #expect(try leavesObjectInOuterPool() == false)
    }
}
