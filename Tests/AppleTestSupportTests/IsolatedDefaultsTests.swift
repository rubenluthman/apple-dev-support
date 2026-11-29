import AppleTestSupport
import Foundation
import Testing

/// Installing swaps a process-wide class method, so these tests run one at a time and uninstall afterward.
@Suite("IsolatedDefaults", .serialized)
@MainActor
struct IsolatedDefaultsTests {
    private let probeKey = "AppleTestSupportTests.isolationProbe"
    private let registeredKey = "AppleTestSupportTests.registeredProbe"

    private func preferencesPlistExists() throws -> Bool {
        let library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
        let folder = library.appendingPathComponent("Preferences")
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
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

    @Test("writes land in the suite, never in the real defaults")
    func writesStayInSuite() throws {
        let real = UserDefaults.standard
        IsolatedDefaults.install()
        defer { IsolatedDefaults.uninstall() }
        UserDefaults.standard.set("x", forKey: probeKey)
        #expect(UserDefaults.standard.string(forKey: probeKey) == "x")
        #expect(real.object(forKey: probeKey) == nil)
        IsolatedDefaults.uninstall()
        #expect(real.object(forKey: probeKey) == nil)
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
        #expect(try !preferencesPlistExists())
        IsolatedDefaults.uninstall()
        #expect(!FileManager.default.fileExists(atPath: location.path))
        #expect(try !preferencesPlistExists())
    }

    @Test("a second install does nothing")
    func installIsIdempotent() {
        IsolatedDefaults.install()
        defer { IsolatedDefaults.uninstall() }
        let first = IsolatedDefaults.location
        IsolatedDefaults.install()
        #expect(IsolatedDefaults.location == first)
    }

    @Test("uninstall leaves a folder that already existed, and the files in it")
    func uninstallKeepsExistingFolder() throws {
        let location = FileManager.default.temporaryDirectory.appendingPathComponent("AppleTestSupport-defaults-existing-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: location, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: location) }
        let unrelated = location.appendingPathComponent("keep.txt")
        try "keep".write(to: unrelated, atomically: true, encoding: .utf8)
        IsolatedDefaults.install(at: location)
        UserDefaults.standard.set("x", forKey: probeKey)
        UserDefaults.standard.synchronize()
        IsolatedDefaults.uninstall()
        var isDirectory: ObjCBool = false
        #expect(FileManager.default.fileExists(atPath: location.path, isDirectory: &isDirectory) && isDirectory.boolValue)
        #expect(try String(contentsOf: unrelated, encoding: .utf8) == "keep")
    }

    #if os(macOS)
    // Exit tests spawn a child process, which Swift Testing runs on macOS but not on iOS, and the closure may not
    // capture values, so the path is a literal: nothing can create a folder under /dev/null.
    @Test("an uncreatable location stops the process")
    func uncreatableLocationStops() async {
        await #expect(processExitsWith: .failure) {
            await IsolatedDefaults.install(at: URL(fileURLWithPath: "/dev/null/AppleTestSupport-defaults"))
        }
    }
    #endif
}
