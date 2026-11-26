import AppKit
import AppleTestSupportAppKit
import Testing

private let flag = "APPLE_TEST_SUPPORT_OFFSCREEN_TEST_FLAG"

private final class InkView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.setFill()
        NSRect(x: 10, y: 10, width: 40, height: 40).fill()
    }
}

/// True when no display shows any part of `rect`.
@MainActor private func isOffEveryDisplay(_ rect: NSRect) -> Bool {
    !NSScreen.screens.contains { $0.frame.intersects(rect) }
}

@MainActor private func makeWindow(at origin: NSPoint, size: NSSize = NSSize(width: 300, height: 200)) -> NSWindow {
    let window = NSWindow(contentRect: NSRect(origin: origin, size: size), styleMask: [.titled], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.ignoresMouseEvents = true
    return window
}

/// Runs `body` with the hook installed and removes it afterward, so no other suite in the process sees it.
@MainActor private func withHook(_ body: () throws -> Void) rethrows {
    #expect(OffscreenWindows.install(showWindowsFlag: flag))
    defer { OffscreenWindows.uninstall() }
    try body()
}

@Suite("OffscreenWindows", .serialized)
@MainActor
struct OffscreenWindowsTests {
    @Test("a window ordered front lands off every display and keeps its logical frame")
    func orderedFront() throws {
        let screen = try #require(NSScreen.main)
        try withHook {
            let window = makeWindow(at: NSPoint(x: screen.visibleFrame.minX + 50, y: screen.visibleFrame.minY + 50))
            defer { window.close() }
            let before = window.frame
            window.orderFront(nil)
            #expect(window.isVisible)
            #expect(isOffEveryDisplay(OffscreenWindows.physicalFrame(of: window)))
            #expect(window.frame == before)
            #expect(OffscreenWindows.physicalFrame(of: window).size == before.size)
        }
    }

    @Test("a window already on a display is moved off it at install, and comes back at uninstall")
    func movedAtInstall() throws {
        let screen = try #require(NSScreen.main)
        let window = makeWindow(at: NSPoint(x: screen.visibleFrame.minX + 50, y: screen.visibleFrame.minY + 50))
        defer { window.close() }
        window.orderFront(nil)
        let before = window.frame
        #expect(!isOffEveryDisplay(window.frame), "precondition: the window starts on a display")
        OffscreenWindows.install(showWindowsFlag: flag)
        #expect(isOffEveryDisplay(OffscreenWindows.physicalFrame(of: window)))
        #expect(window.frame == before)
        OffscreenWindows.uninstall()
        #expect(window.frame == before)
        #expect(!isOffEveryDisplay(window.frame))
    }

    @Test("AppKit's constraint and later frame changes do not pull a window back, and a frame reads back as set")
    func constraintDoesNotPullBack() throws {
        let screen = try #require(NSScreen.main)
        try withHook {
            let window = makeWindow(at: NSPoint(x: screen.visibleFrame.minX + 50, y: screen.visibleFrame.minY + 50))
            defer { window.close() }
            window.orderFront(nil)
            let wanted = NSRect(x: screen.visibleFrame.minX + 120, y: screen.visibleFrame.minY + 80, width: 260, height: 180)
            #expect(window.constrainFrameRect(wanted, to: screen) == wanted)
            window.setFrame(wanted, display: false)
            #expect(window.frame == wanted)
            #expect(isOffEveryDisplay(OffscreenWindows.physicalFrame(of: window)))
            window.setFrameOrigin(NSPoint(x: wanted.minX + 10, y: wanted.minY + 10))
            #expect(window.frame.origin == NSPoint(x: wanted.minX + 10, y: wanted.minY + 10))
            window.setFrame(wanted, display: false, animate: false)
            #expect(window.frame == wanted)
            #expect(isOffEveryDisplay(OffscreenWindows.physicalFrame(of: window)))
        }
    }

    @Test("a shifted window reports the main screen")
    func screenIsMain() throws {
        let screen = try #require(NSScreen.main)
        try withHook {
            let window = makeWindow(at: NSPoint(x: screen.visibleFrame.minX + 50, y: screen.visibleFrame.minY + 50))
            defer { window.close() }
            window.orderFront(nil)
            #expect(window.screen === NSScreen.main)
        }
    }

    @Test("a sheet and its parent stay off every display")
    func sheetStaysOff() throws {
        let screen = try #require(NSScreen.main)
        try withHook {
            let parent = makeWindow(at: NSPoint(x: screen.visibleFrame.minX + 50, y: screen.visibleFrame.minY + 200), size: NSSize(width: 500, height: 400))
            let sheet = makeWindow(at: .zero, size: NSSize(width: 300, height: 150))
            defer { parent.close(); sheet.close() }
            parent.orderFront(nil)
            parent.beginSheet(sheet)
            #expect(parent.attachedSheet === sheet)
            #expect(isOffEveryDisplay(OffscreenWindows.physicalFrame(of: parent)))
            #expect(isOffEveryDisplay(OffscreenWindows.physicalFrame(of: sheet)))
            parent.endSheet(sheet)
        }
    }

    @Test("a child window follows its parent off screen")
    func childStaysOff() throws {
        let screen = try #require(NSScreen.main)
        try withHook {
            let parent = makeWindow(at: NSPoint(x: screen.visibleFrame.minX + 50, y: screen.visibleFrame.minY + 200))
            let child = makeWindow(at: NSPoint(x: screen.visibleFrame.minX + 80, y: screen.visibleFrame.minY + 150), size: NSSize(width: 100, height: 60))
            defer { parent.close(); child.close() }
            parent.addChildWindow(child, ordered: .above)
            let relative = NSPoint(x: child.frame.minX - parent.frame.minX, y: child.frame.minY - parent.frame.minY)
            parent.orderFront(nil)
            child.orderFront(nil)
            #expect(isOffEveryDisplay(OffscreenWindows.physicalFrame(of: parent)))
            #expect(isOffEveryDisplay(OffscreenWindows.physicalFrame(of: child)))
            #expect(NSPoint(x: child.frame.minX - parent.frame.minX, y: child.frame.minY - parent.frame.minY) == relative)
        }
    }

    @Test("a window still draws while it is off screen")
    func drawsOffscreen() throws {
        let screen = try #require(NSScreen.main)
        try withHook {
            let window = makeWindow(at: NSPoint(x: screen.visibleFrame.minX + 50, y: screen.visibleFrame.minY + 50))
            defer { window.close() }
            let view = InkView(frame: NSRect(x: 0, y: 0, width: 300, height: 200))
            window.contentView = view
            window.orderFront(nil)
            #expect(isOffEveryDisplay(OffscreenWindows.physicalFrame(of: window)))
            let ink = PixelProbe.inkPixelCount(in: view, rect: view.bounds)
            #expect((ink ?? 0) > 0)
        }
    }

    @Test("the show-windows flag set to 1 skips the install")
    func flagSkips() throws {
        setenv(flag, "1", 1)
        defer { unsetenv(flag) }
        #expect(OffscreenWindows.install(showWindowsFlag: flag) == false)
        #expect(!OffscreenWindows.isInstalled)
        let screen = try #require(NSScreen.main)
        let window = makeWindow(at: NSPoint(x: screen.visibleFrame.minX + 50, y: screen.visibleFrame.minY + 50))
        defer { window.close() }
        window.orderFront(nil)
        #expect(!isOffEveryDisplay(window.frame))
    }

    @Test("a flag set to anything but 1 still installs, and installing twice is one install")
    func idempotent() throws {
        setenv(flag, "0", 1)
        defer { unsetenv(flag) }
        #expect(OffscreenWindows.install(showWindowsFlag: flag))
        #expect(OffscreenWindows.install(showWindowsFlag: flag))
        let screen = try #require(NSScreen.main)
        let window = makeWindow(at: NSPoint(x: screen.visibleFrame.minX + 50, y: screen.visibleFrame.minY + 50))
        defer { window.close() }
        let before = window.frame
        window.orderFront(nil)
        OffscreenWindows.uninstall()
        #expect(!OffscreenWindows.isInstalled)
        #expect(OffscreenWindows.physicalFrame(of: window) == before)
        #expect(window.frame == before)
    }
}
