import AppleAppSupport
import Foundation
import Testing

@Suite struct FolderBookmarkTests {
    private let key = "test.folderBookmark"

    private func makeDefaults() throws -> (UserDefaults, cleanup: () -> Void) {
        let name = "FolderBookmarkTests-" + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: name))
        return (defaults, { defaults.removePersistentDomain(forName: name) })
    }

    private func makeFolder() throws -> URL {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("FolderBookmarkTests-" + UUID().uuidString)
        let folder = root.appendingPathComponent("chosen")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // The temporary directory is a symlink on macOS; compare resolved paths.
        return folder.resolvingSymlinksInPath()
    }

    @Test func nothingStoredResolvesToNil() throws {
        let (defaults, cleanup) = try makeDefaults()
        defer { cleanup() }
        let bookmark = FolderBookmark(key: key, defaults: defaults)
        #expect(bookmark.resolve() == nil)
        #expect(bookmark.withAccess { _ in 1 } == nil)
    }

    @Test func savedFolderResolvesToTheSameFolder() throws {
        let (defaults, cleanup) = try makeDefaults()
        defer { cleanup() }
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        let bookmark = FolderBookmark(key: key, defaults: defaults)
        try bookmark.save(folder)
        #expect(bookmark.resolve()?.resolvingSymlinksInPath() == folder)
    }

    @Test func aStaleBookmarkIsRefreshed() throws {
        let (defaults, cleanup) = try makeDefaults()
        defer { cleanup() }
        let folder = try makeFolder()
        let root = folder.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: root) }
        let bookmark = FolderBookmark(key: key, defaults: defaults)
        try bookmark.save(folder)
        let before = try #require(defaults.data(forKey: key))

        let moved = root.appendingPathComponent("renamed")
        try FileManager.default.moveItem(at: folder, to: moved)

        let resolved = try #require(bookmark.resolve())
        #expect(resolved.resolvingSymlinksInPath().lastPathComponent == "renamed")
        let after = try #require(defaults.data(forKey: key))
        #expect(after != before)
        // The refreshed bookmark resolves on its own.
        #expect(bookmark.resolve()?.resolvingSymlinksInPath().lastPathComponent == "renamed")
    }

    @Test func aDeletedFolderResolvesToNil() throws {
        let (defaults, cleanup) = try makeDefaults()
        defer { cleanup() }
        let folder = try makeFolder()
        let root = folder.deletingLastPathComponent()
        let bookmark = FolderBookmark(key: key, defaults: defaults)
        try bookmark.save(folder)
        try FileManager.default.removeItem(at: root)
        #expect(bookmark.resolve() == nil)
        #expect(bookmark.withAccess { _ in 1 } == nil)
    }

    #if os(macOS)
    @Test func aFolderInTheTrashIsNotReachableUntilItIsPutBack() throws {
        let (defaults, cleanup) = try makeDefaults()
        defer { cleanup() }
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        let bookmark = FolderBookmark(key: key, defaults: defaults)
        try bookmark.save(folder)
        #expect(!FolderBookmark.isInTrash(folder))

        var result: NSURL?
        try FileManager.default.trashItem(at: folder, resultingItemURL: &result)
        let trashed = try #require(result as URL?)
        defer { try? FileManager.default.removeItem(at: trashed) }
        #expect(bookmark.withAccess { _ in 1 } == nil)
        let resolved = try #require(bookmark.resolve())
        #expect(FolderBookmark.isInTrash(resolved))

        try FileManager.default.moveItem(at: trashed, to: folder)
        #expect(bookmark.withAccess { _ in 1 } == 1)
    }
    #endif

    @Test(arguments: ["/v/.Trash/chosen", "/v/.Trashes/501/chosen", "/v/.Trash"])
    func aTrashFolderIsKnownByItsName(path: String) {
        #expect(FolderBookmark.isInTrash(URL(fileURLWithPath: path, isDirectory: true)))
    }

    @Test(arguments: ["/v/Trash/chosen", "/v/my.Trash/chosen", "/v/chosen"])
    func anotherFolderIsNotTheTrash(path: String) {
        #expect(!FolderBookmark.isInTrash(URL(fileURLWithPath: path, isDirectory: true)))
    }

    @Test func clearForgetsTheFolder() throws {
        let (defaults, cleanup) = try makeDefaults()
        defer { cleanup() }
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        let bookmark = FolderBookmark(key: key, defaults: defaults)
        try bookmark.save(folder)
        bookmark.clear()
        #expect(defaults.data(forKey: key) == nil)
        #expect(bookmark.resolve() == nil)
    }

    @Test func withAccessRunsTheBodyOnAReachableFolderAndRethrows() throws {
        let (defaults, cleanup) = try makeDefaults()
        defer { cleanup() }
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        let bookmark = FolderBookmark(key: key, defaults: defaults)
        try bookmark.save(folder)
        let name = bookmark.withAccess { $0.resolvingSymlinksInPath().lastPathComponent }
        #expect(name == "chosen")
        struct Boom: Error {}
        #expect(throws: Boom.self) { try bookmark.withAccess { _ in throw Boom() } }
    }

    @Test func staticAccessIsANoOpForAPlainURL() throws {
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        #expect(FolderBookmark.withAccess(to: folder) { 7 } == 7)
    }
}
