import AppleTestSupport
import Foundation
import Testing

/// Installing swaps a process-wide class method, so these tests run one at a time and uninstall afterward.
@Suite("IsolatedDefaults", .serialized)
@MainActor
struct IsolatedDefaultsTests {
    private let probeKey = "AppleTestSupportTests.isolationProbe"
    private let registeredKey = "AppleTestSupportTests.registeredProbe"

    private func preferencesPlistExists() -> Bool {
        let library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
        let folder = library.appendingPathComponent("Preferences")
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.contains { $0.contains("AppleTestSupport-defaults") }
    }

    @Test("standard becomes the suite, and uninstall puts the real one back")
    func swapsAndRestores() throws {
        let real = UserDefaults.standard
        IsolatedDefaults.install()
        defer { IsolatedDefaults.uninstall() }
        #expect(IsolatedDefaults.isActive)
        #expect(UserDefaults.standard !== real)
        IsolatedDefaults.uninstall()
        #expect(!IsolatedDefaults.isActive)
        #expect(UserDefaults.standard === real)
    }

    @Test("writes land in the suite, never in the real domain")
    func writesStayInSuite() throws {
        let realDomainBefore = UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "")
        IsolatedDefaults.install()
        defer { IsolatedDefaults.uninstall() }
        UserDefaults.standard.set("x", forKey: probeKey)
        #expect(UserDefaults.standard.string(forKey: probeKey) == "x")
        let realDomain = UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "")
        #expect(realDomain?[probeKey] == nil)
        #expect(realDomainBefore?[probeKey] == nil)
        IsolatedDefaults.uninstall()
        #expect(UserDefaults.standard.object(forKey: probeKey) == nil)
    }

    @Test("defaults registered on the real object are visible through the isolated standard")
    func registeredDefaultsCarryOver() {
        UserDefaults.standard.register(defaults: [registeredKey: true])
        IsolatedDefaults.install()
        defer { IsolatedDefaults.uninstall() }
        #expect(UserDefaults.standard.object(forKey: registeredKey) as? Bool == true)
    }

    @Test("the suite lives in the given folder and leaves no plist in ~/Library/Preferences")
    func leavesNoPreferencesPlist() throws {
        let location = FileManager.default.temporaryDirectory.appendingPathComponent("AppleTestSupport-defaults-test-\(UUID().uuidString)")
        IsolatedDefaults.install(at: location)
        UserDefaults.standard.set("x", forKey: probeKey)
        UserDefaults.standard.synchronize()
        #expect(IsolatedDefaults.location == location)
        #expect(!preferencesPlistExists())
        IsolatedDefaults.uninstall()
        #expect(!FileManager.default.fileExists(atPath: location.path))
        #expect(!preferencesPlistExists())
    }

    @Test("a second install does nothing")
    func installIsIdempotent() {
        IsolatedDefaults.install()
        defer { IsolatedDefaults.uninstall() }
        let first = IsolatedDefaults.location
        IsolatedDefaults.install()
        #expect(IsolatedDefaults.location == first)
    }
}
