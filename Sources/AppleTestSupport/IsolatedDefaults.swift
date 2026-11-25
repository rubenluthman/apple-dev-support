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
    nonisolated(unsafe) private static var state: State?
    nonisolated(unsafe) private static let realStandard = UserDefaults.standard

    private struct State {
        let suite: UserDefaults
        let directory: URL
        let original: IMP
        let method: Method
    }

    /// The folder that holds one process's suite when no location is given: unique per call.
    public static func defaultLocation() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("AppleTestSupport-defaults-\(ProcessInfo.processInfo.processIdentifier)-\(UUID().uuidString)", isDirectory: true)
    }

    /// Swaps `UserDefaults.standard` for a suite stored in `location`. Does nothing when already installed.
    /// - Parameter location: A folder to hold the suite's plist; created if needed and deleted by ``uninstall()``.
    @MainActor
    public static func install(at location: URL = defaultLocation()) {
        guard state == nil else { return }
        try? FileManager.default.createDirectory(at: location, withIntermediateDirectories: true)
        let suiteName = location.appendingPathComponent("suite").path
        guard let isolated = UserDefaults(suiteName: suiteName) else { return }
        isolated.removePersistentDomain(forName: suiteName)
        // The launched app registered its defaults on the real object; a swizzled `standard` must carry them.
        isolated.register(defaults: realStandard.volatileDomain(forName: UserDefaults.registrationDomain))
        guard let method = class_getClassMethod(UserDefaults.self, NSSelectorFromString("standardUserDefaults")) else { return }
        let replacement: @convention(block) (AnyObject) -> UserDefaults = { _ in isolated }
        let original = method_setImplementation(method, imp_implementationWithBlock(replacement))
        state = State(suite: isolated, directory: location, original: original, method: method)
    }

    /// Puts the real `UserDefaults.standard` back and deletes the suite's folder. For tests of this helper; a
    /// test bundle installs once and never uninstalls.
    @MainActor
    public static func uninstall() {
        guard let current = state else { return }
        method_setImplementation(current.method, current.original)
        current.suite.removePersistentDomain(forName: current.directory.appendingPathComponent("suite").path)
        try? FileManager.default.removeItem(at: current.directory)
        state = nil
    }

    /// True when `UserDefaults.standard` is the throwaway suite, not the host's own domain.
    public static var isActive: Bool {
        guard let state else { return false }
        return UserDefaults.standard === state.suite
    }

    /// The folder holding the active suite, or `nil` when not installed.
    public static var location: URL? { state?.directory }
}
