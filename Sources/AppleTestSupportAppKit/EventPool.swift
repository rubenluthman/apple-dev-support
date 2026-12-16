import AppKit
import AppleTestSupport

/// Gives each event the test host handles its own autorelease pool.
///
/// While an async test waits, XCTest takes events from the queue and passes them to `NSApplication.sendEvent(_:)`
/// itself, with no pool around the call. AppKit autoreleases the window while it handles the event, so in an
/// app-hosted run every window that was open then stayed alive until the process ended.
@MainActor
enum EventPool {
    private static let swizzles = SwizzleSet()

    /// Installs the pool for the rest of the process. Does nothing when it is already installed.
    static func install() {
        if swizzles.isInstalled { return }
        let selector = #selector(NSApplication.sendEvent(_:))
        typealias SendEvent = @convention(c) (NSApplication, Selector, NSEvent) -> Void
        let method = class_getInstanceMethod(NSApplication.self, selector)!
        let original = unsafeBitCast(method_getImplementation(method), to: SendEvent.self)
        let block: @convention(block) (NSApplication, NSEvent) -> Void = { app, event in
            autoreleasepool { original(app, selector, event) }
        }
        swizzles.replace(NSApplication.self, selector, with: block)
    }

    /// For the test of the pool itself.
    static func uninstall() { swizzles.uninstall() }
}
