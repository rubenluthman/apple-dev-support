import Foundation
import ObjectiveC

/// Gives the whole test process its own `UserDefaults.standard`.
///
/// A test bundle hosted by an app runs inside that app, so `UserDefaults.standard` is the app's own settings
/// domain: a test that wrote a key changed the settings of whoever ran it, and a test that read a key failed on
/// their preferences. ``install(at:)`` swaps `+[NSUserDefaults standardUserDefaults]` for a throwaway suite,
/// once, before any test. Production code and `@AppStorage` both reach the suite through
/// `UserDefaults.standard`, so every test is isolated with no per-test save and restore (which misses keys the
/// code under test writes, races with parallel tests, and leaves settings changed when a run crashes).
///
/// The suite starts empty and carries the defaults the host registered on the real object, so tests see factory
/// settings. Call ``install(at:)`` from the test bundle's principal class, before any test runs.
///
/// The suite is named by an absolute path in a temporary folder. A suite named like a bundle identifier leaves a
/// plist in `~/Library/Preferences` that `removePersistentDomain` does not remove.
public enum IsolatedDefaults {
    /// Guarded by `lock`: `install` and `uninstall` run on the main actor, but `isActive` and `location` are
    /// nonisolated and can be read from any thread.
    nonisolated(unsafe) private static var state: State?
    private static let lock = NSLock()
    // `UserDefaults` is not `Sendable` in the current SDK (checked 2026-11-25). Safe here: a `let` set once, only
    // read inside `install(at:)` (main actor), and `UserDefaults` itself is documented as thread-safe.
    nonisolated(unsafe) private static let realStandard = UserDefaults.standard

    private struct State {
        let suite: UserDefaults
        let directory: URL
        /// True when `install(at:)` made the folder, so `uninstall()` may delete it; a caller's folder stays.
        let createdDirectory: Bool
        let original: IMP
        let method: Method
    }

    /// The folder that holds one process's suite when no location is given: unique per call.
    public static func defaultLocation() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("AppleTestSupport-defaults-\(ProcessInfo.processInfo.processIdentifier)-\(UUID().uuidString)", isDirectory: true)
    }

    /// Swaps `UserDefaults.standard` for a suite stored in `location`. Does nothing when already installed.
    ///
    /// Stops the process with a message when it cannot install (the folder can't be created, the suite can't be
    /// opened, or the method can't be found), because a helper that isolates tests must not fail quietly.
    /// - Parameter location: A folder to hold the suite's plist; created if needed. ``uninstall()`` deletes it only
    ///   when this call created it.
    @MainActor
    public static func install(at location: URL = defaultLocation()) {
        lock.lock()
        defer { lock.unlock() }
        guard state == nil else { return }
        let existed = FileManager.default.fileExists(atPath: location.path)
        do {
            try FileManager.default.createDirectory(at: location, withIntermediateDirectories: true)
        } catch {
            preconditionFailure("IsolatedDefaults: cannot create the folder \(location.path): \(error)")
        }
        let suiteName = location.appendingPathComponent("suite").path
        guard let isolated = UserDefaults(suiteName: suiteName) else {
            preconditionFailure("IsolatedDefaults: UserDefaults(suiteName:) returned nil for \(suiteName)")
        }
        isolated.removePersistentDomain(forName: suiteName)
        // The launched app registered its defaults on the real object; a swizzled `standard` must carry them.
        isolated.register(defaults: realStandard.volatileDomain(forName: UserDefaults.registrationDomain))
        let selector = NSSelectorFromString("standardUserDefaults")
        guard let method = class_getClassMethod(UserDefaults.self, selector) else {
            preconditionFailure("IsolatedDefaults: no class method \(NSStringFromSelector(selector)) on UserDefaults")
        }
        let replacement: @convention(block) (AnyObject) -> UserDefaults = { _ in isolated }
        let original = method_setImplementation(method, imp_implementationWithBlock(replacement))
        state = State(suite: isolated, directory: location, createdDirectory: !existed, original: original, method: method)
    }

    /// Puts the real `UserDefaults.standard` back and removes the suite. Deletes the folder only when
    /// ``install(at:)`` created it. For tests of this helper; a test bundle installs once and never uninstalls.
    @MainActor
    public static func uninstall() {
        lock.lock()
        defer { lock.unlock() }
        guard let current = state else { return }
        method_setImplementation(current.method, current.original)
        let suiteName = current.directory.appendingPathComponent("suite").path
        current.suite.removePersistentDomain(forName: suiteName)
        if current.createdDirectory {
            try? FileManager.default.removeItem(at: current.directory)
        } else {
            try? FileManager.default.removeItem(atPath: suiteName + ".plist")
        }
        state = nil
    }

    /// True when `UserDefaults.standard` is the throwaway suite, not the host's own domain.
    public static var isActive: Bool {
        lock.lock()
        let suite = state?.suite
        lock.unlock()
        guard let suite else { return false }
        return UserDefaults.standard === suite
    }

    /// The folder holding the active suite, or `nil` when not installed.
    public static var location: URL? {
        lock.lock()
        defer { lock.unlock() }
        return state?.directory
    }
}
