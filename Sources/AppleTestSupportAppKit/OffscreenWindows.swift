import AppKit
import AppleTestSupport
import ObjectiveC

/// Keeps every window of a test host outside all displays, so an app-hosted test run does not cover the screen.
///
/// An app-hosted run opens real windows and keeps them open for the whole run. Call ``install(showWindowsFlag:)``
/// once from the test bundle's principal class and every window the host orders in is moved to a fixed offset left
/// of all displays. The window stays a real window: it draws, commits layers, renders through `cacheDisplay` and
/// keeps its backing scale. Only the window server has nothing to show.
///
/// **Logical and physical frames.** A test that sets a frame and reads it back must see the same frame, so the
/// hook keeps two views of each window it manages. `NSWindow.frame` and the frame setters speak *logical*
/// coordinates, the ones a test would see on a screen; the window server holds the *physical* frame, shifted by a
/// fixed offset. A test compares frames, sizes and relative positions as if the window were on screen.
/// ``physicalFrame(of:)`` returns the shifted frame.
///
/// A window is managed once it is ordered in (or when it already sits off screen). Before that, the setters behave
/// as AppKit does. Sheets, child windows and helper windows are shifted when they are ordered in, and AppKit's
/// frame constraint (`constrainFrameRect(_:to:)`) leaves a managed window where it is.
///
/// Limits:
/// - A shifted window has no screen on its own. `NSWindow.screen` returns the main screen for it instead, so code
///   that sizes a window against its screen keeps working.
/// - Conversions to and from screen coordinates (`convertToScreen(_:)`, `NSEvent.mouseLocation`) use the window
///   server's physical coordinates and do not match the logical frame.
/// - A window shown by someone else's process, such as a system panel, is not touched.
@MainActor
public enum OffscreenWindows {
    /// True while the hook is installed.
    public static var isInstalled: Bool { Hook.state != nil }

    /// Installs the hook and moves the windows that already sit on a display.
    ///
    /// Does nothing when the process environment variable `showWindowsFlag` is `1`, so a developer can watch the
    /// windows while debugging, and does nothing when the hook is already installed. Returns whether the hook is
    /// installed afterward.
    @discardableResult
    public static func install(showWindowsFlag: String) -> Bool {
        EventPool.install()
        if Hook.state != nil { return true }
        if ProcessInfo.processInfo.environment[showWindowsFlag] == "1" { return false }
        Hook.install()
        return true
    }

    /// Removes the hook and puts every shifted window back at its logical frame. A host never needs this; it is
    /// for tests of the hook itself and for a run that wants its windows back.
    public static func uninstall() {
        Hook.uninstall()
    }

    /// The frame the window server holds for `window`. It differs from `window.frame` by the fixed offset while
    /// the hook manages the window, and equals it otherwise.
    public static func physicalFrame(of window: NSWindow) -> NSRect {
        guard let state = Hook.state else { return window.frame }
        return state.rawFrame(window)
    }

    /// The fixed horizontal offset, in points, between a managed window's logical and physical frames. `nil`
    /// while the hook is not installed.
    public static var offset: CGFloat? { Hook.state?.offset }
}

/// `NSWindow` is main-thread-only, so the swizzled methods run there; a call from another thread traps.
@MainActor
private final class HookState {
    let offset: CGFloat
    /// A physical frame starts left of this; a logical one never does.
    let threshold: CGFloat
    let swizzles = SwizzleSet()
    let originalFrame: @convention(c) (NSWindow, Selector) -> NSRect
    let originalSetFrame: @convention(c) (NSWindow, Selector, NSRect, Bool) -> Void
    let setFrameSelector = #selector(NSWindow.setFrame(_:display:))
    let frameSelector = #selector(getter: NSWindow.frame)

    init(offset: CGFloat, threshold: CGFloat) {
        self.offset = offset
        self.threshold = threshold
        typealias FrameFn = @convention(c) (NSWindow, Selector) -> NSRect
        typealias SetFrameFn = @convention(c) (NSWindow, Selector, NSRect, Bool) -> Void
        let frameMethod = class_getInstanceMethod(NSWindow.self, frameSelector)!
        let setMethod = class_getInstanceMethod(NSWindow.self, setFrameSelector)!
        originalFrame = unsafeBitCast(method_getImplementation(frameMethod), to: FrameFn.self)
        originalSetFrame = unsafeBitCast(method_getImplementation(setMethod), to: SetFrameFn.self)
    }

    func rawFrame(_ window: NSWindow) -> NSRect { originalFrame(window, frameSelector) }
    func isPhysical(_ rect: NSRect) -> Bool { rect.minX < threshold }
    func isShifted(_ window: NSWindow) -> Bool { isPhysical(rawFrame(window)) }
    /// A window the hook speaks logical coordinates for: one on the window server, or one already shifted.
    func isManaged(_ window: NSWindow) -> Bool { window.isVisible || isShifted(window) }

    func physical(_ rect: NSRect, for window: NSWindow) -> NSRect {
        guard !isPhysical(rect), isManaged(window) else { return rect }
        return rect.offsetBy(dx: -offset, dy: 0)
    }

    func physical(_ point: NSPoint, for window: NSWindow) -> NSPoint {
        guard point.x >= threshold, isManaged(window) else { return point }
        return NSPoint(x: point.x - offset, y: point.y)
    }

    func shift(_ window: NSWindow) {
        let raw = rawFrame(window)
        guard !isPhysical(raw) else { return }
        originalSetFrame(window, setFrameSelector, raw.offsetBy(dx: -offset, dy: 0), false)
    }
}

private enum Hook {
    nonisolated(unsafe) static var state: HookState?

    @MainActor static func install() {
        let union = NSScreen.screens.map(\.frame).reduce(NSRect.null) { $0.union($1) }
        let base = union.isNull ? NSRect.zero : union
        // Beyond the union by more than any window is wide, so a shifted window never reaches a display.
        let offset = (base.width + 40_000).rounded(.up)
        let state = HookState(offset: offset, threshold: base.minX - offset / 2)
        Hook.state = state
        let cls: AnyClass = NSWindow.self
        let set = state.swizzles

        let frameBlock: @convention(block) (NSWindow) -> NSRect = { w in
            MainActor.assumeIsolated {
                let raw = state.rawFrame(w)
                return state.isPhysical(raw) ? raw.offsetBy(dx: state.offset, dy: 0) : raw
            }
        }
        set.replace(cls, state.frameSelector, with: frameBlock)

        typealias SetFrameDisplay = @convention(c) (NSWindow, Selector, NSRect, Bool) -> Void
        typealias SetFrameAnimate = @convention(c) (NSWindow, Selector, NSRect, Bool, Bool) -> Void
        typealias SetPoint = @convention(c) (NSWindow, Selector, NSPoint) -> Void
        typealias Constrain = @convention(c) (NSWindow, Selector, NSRect, NSScreen?) -> NSRect
        typealias OrderFn = @convention(c) (NSWindow, Selector, NSWindow.OrderingMode, Int) -> Void
        typealias ScreenFn = @convention(c) (NSWindow, Selector) -> NSScreen?

        func original<T>(_ sel: Selector, as: T.Type) -> T {
            unsafeBitCast(method_getImplementation(class_getInstanceMethod(cls, sel)!), to: T.self)
        }

        let setFrameSel = #selector(NSWindow.setFrame(_:display:))
        let setFrameDisplay = original(setFrameSel, as: SetFrameDisplay.self)
        let b1: @convention(block) (NSWindow, NSRect, Bool) -> Void = { w, r, d in
            MainActor.assumeIsolated {
                setFrameDisplay(w, setFrameSel, state.physical(r, for: w), d)
            }
        }
        set.replace(cls, setFrameSel, with: b1)

        let animSel = #selector(NSWindow.setFrame(_:display:animate:))
        let setFrameAnimate = original(animSel, as: SetFrameAnimate.self)
        let b2: @convention(block) (NSWindow, NSRect, Bool, Bool) -> Void = { w, r, d, a in
            MainActor.assumeIsolated {
                setFrameAnimate(w, animSel, state.physical(r, for: w), d, a)
            }
        }
        set.replace(cls, animSel, with: b2)

        let originSel = #selector(NSWindow.setFrameOrigin(_:))
        let setOrigin = original(originSel, as: SetPoint.self)
        let b3: @convention(block) (NSWindow, NSPoint) -> Void = { w, p in
            MainActor.assumeIsolated {
                setOrigin(w, originSel, state.physical(p, for: w))
            }
        }
        set.replace(cls, originSel, with: b3)

        let topLeftSel = #selector(NSWindow.setFrameTopLeftPoint(_:))
        let setTopLeft = original(topLeftSel, as: SetPoint.self)
        let b4: @convention(block) (NSWindow, NSPoint) -> Void = { w, p in
            MainActor.assumeIsolated {
                setTopLeft(w, topLeftSel, state.physical(p, for: w))
            }
        }
        set.replace(cls, topLeftSel, with: b4)

        let constrainSel = #selector(NSWindow.constrainFrameRect(_:to:))
        let constrain = original(constrainSel, as: Constrain.self)
        let b5: @convention(block) (NSWindow, NSRect, NSScreen?) -> NSRect = { w, r, s in
            MainActor.assumeIsolated {
                if state.isPhysical(r) || state.isManaged(w) { return r }
                return constrain(w, constrainSel, r, s)
            }
        }
        set.replace(cls, constrainSel, with: b5)

        let orderSel = #selector(NSWindow.order(_:relativeTo:))
        let order = original(orderSel, as: OrderFn.self)
        let b6: @convention(block) (NSWindow, NSWindow.OrderingMode, Int) -> Void = { w, mode, rel in
            MainActor.assumeIsolated {
                if mode != .out { state.shift(w) }
                order(w, orderSel, mode, rel)
            }
        }
        set.replace(cls, orderSel, with: b6)

        let screenSel = #selector(getter: NSWindow.screen)
        let screen = original(screenSel, as: ScreenFn.self)
        let b7: @convention(block) (NSWindow) -> NSScreen? = { w in
            MainActor.preconditionIsolated()  // `NSScreen?` is not `Sendable`, so `assumeIsolated` cannot return it
            if let own = screen(w, screenSel) { return own }
            return state.isManaged(w) ? (NSScreen.main ?? NSScreen.screens.first) : nil
        }
        set.replace(cls, screenSel, with: b7)

        for window in NSApp?.windows.sorted(by: { ($0.parent == nil ? 0 : 1) < ($1.parent == nil ? 0 : 1) }) ?? []
        where window.isVisible {
            state.shift(window)  // a parent's move carries its children, which then read as shifted
        }
    }

    @MainActor static func uninstall() {
        guard let state else { return }
        Hook.state = nil
        let moved = (NSApp?.windows ?? []).filter { state.isShifted($0) }
        state.swizzles.uninstall()
        for window in moved where window.frame.minX < state.threshold {
            window.setFrame(window.frame.offsetBy(dx: state.offset, dy: 0), display: false)
        }
    }
}
