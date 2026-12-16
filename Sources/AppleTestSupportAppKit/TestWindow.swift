import AppKit
import AppleTestSupport
import Testing

/// The one way a test makes an `NSWindow`.
///
/// Test windows sit on the real screen for the length of a run, so each one
/// - is never released on close (AppKit's own release plus ARC double-frees the window in a test host),
/// - ignores the mouse, so a stray click can neither make it key nor scroll it mid-assertion,
/// - lies inside the main screen's visible frame, and
/// - is closed when the test that made it ends, if the test is in a suite with the ``Trait/windowScope`` trait.
///
/// A test closes only windows it made. It never sweeps `NSApp.windows` or `NSDocumentController.shared`, which
/// belong to the host app and to other tests.
@MainActor
public enum TestWindow {
    public static func make(
        contentRect: NSRect = NSRect(x: 0, y: 0, width: 400, height: 300),
        styleMask: NSWindow.StyleMask = [.titled],
        backing: NSWindow.BackingStoreType = .buffered,
        defer deferred: Bool = false
    ) -> NSWindow {
        EventPool.install()
        let window = NSWindow(contentRect: contentRect, styleMask: styleMask, backing: backing, defer: deferred)
        window.isReleasedWhenClosed = false
        window.ignoresMouseEvents = true
        fitIntoScreen(window)
        WindowBag.current?.add(window)
        return window
    }

    /// Moves and, when the window is larger than the screen, shrinks it so its frame is inside the visible frame.
    public static func fitIntoScreen(_ window: NSWindow) {
        guard let visible = NSScreen.main?.visibleFrame else { return }
        var frame = window.frame
        frame.size.width = min(frame.width, visible.width)
        frame.size.height = min(frame.height, visible.height)
        frame.origin.x = min(max(frame.origin.x, visible.minX), visible.maxX - frame.width)
        frame.origin.y = min(max(frame.origin.y, visible.minY), visible.maxY - frame.height)
        if frame != window.frame { window.setFrame(frame, display: false) }
    }
}

/// The windows one test made, closed when it ends.
@MainActor
public final class WindowBag {
    /// The bag of the test running now, set by ``WindowScope``; `nil` outside one.
    @TaskLocal public static var current: WindowBag?
    private var windows: [NSWindow] = []

    public init() {}

    /// The windows the bag holds.
    public var allWindows: [NSWindow] { windows }

    public func add(_ window: NSWindow) { windows.append(window) }

    /// For a test that checks the window is released: the bag must not hold it.
    public func forget(_ window: NSWindow) { windows.removeAll { $0 === window } }

    /// Closes every window the bag holds and empties it.
    public func closeAll() {
        for window in windows { window.close() }
        windows.removeAll()
    }
}

/// Closes every window a test made with ``TestWindow/make(contentRect:styleMask:backing:defer:)`` after the test
/// ends, even when it throws. Apply it with `@Suite(.windowScope)` or `@Test(.windowScope)`.
public struct WindowScope: SuiteTrait, TestTrait, TestScoping {
    public init() {}

    public var isRecursive: Bool { true }

    public func provideScope(for test: Test, testCase: Test.Case?, performing function: @Sendable () async throws -> Void) async throws {
        guard testCase != nil else { return try await function() }
        try await Self.run(function)
    }

    /// Runs `body` with a fresh ``WindowBag`` as the current one and closes its windows afterward, also when
    /// `body` throws. The trait calls this; call it directly to scope a block of code that is not a test.
    public static func run(_ body: @Sendable () async throws -> Void) async throws {
        let bag = await MainActor.run { WindowBag() }
        do {
            try await WindowBag.$current.withValue(bag) { try await body() }
        } catch {
            await MainActor.run { bag.closeAll() }
            throw error
        }
        await MainActor.run { bag.closeAll() }
    }
}

extension Trait where Self == WindowScope {
    /// Closes the windows a test made with `TestWindow.make` when the test ends.
    public static var windowScope: Self { WindowScope() }
}
