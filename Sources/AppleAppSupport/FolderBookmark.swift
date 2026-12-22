import Foundation

/// A user-chosen folder kept as a bookmark in `UserDefaults`, so it survives a move or rename.
///
/// Works in a Mac app without a sandbox and in an iOS app whose folder came from the document picker.
public struct FolderBookmark: @unchecked Sendable {
    // `UserDefaults` is documented as thread-safe; the struct holds no other mutable state.
    private let defaults: UserDefaults
    public let key: String

    public init(key: String, defaults: UserDefaults = .standard) {
        self.key = key
        self.defaults = defaults
    }

    #if os(iOS)
    private static let creationOptions: URL.BookmarkCreationOptions = .minimalBookmark
    #else
    private static let creationOptions: URL.BookmarkCreationOptions = []
    #endif

    /// Stores a bookmark to `folder`. Starts security-scoped access first, where `folder` has any.
    public func save(_ folder: URL) throws {
        let data = try Self.withAccess(to: folder) {
            try folder.bookmarkData(options: Self.creationOptions, includingResourceValuesForKeys: nil, relativeTo: nil)
        }
        defaults.set(data, forKey: key)
    }

    /// The stored folder, or `nil` when none is set or the bookmark no longer resolves.
    /// A stale bookmark is stored again from the resolved URL.
    public func resolve() -> URL? {
        guard let data = defaults.data(forKey: key) else { return nil }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: data, options: [], relativeTo: nil, bookmarkDataIsStale: &stale) else {
            return nil
        }
        if stale { try? save(url) }
        return url
    }

    /// Forgets the stored folder.
    public func clear() {
        defaults.removeObject(forKey: key)
    }

    /// Runs `body` with the resolved folder inside its security scope, and ends the scope afterwards.
    /// Returns `nil` without running `body` when no folder is stored, it is no longer reachable, or it is in the
    /// Trash. What is written there goes when the Trash is emptied; `resolve()` still returns the folder.
    public func withAccess<T>(_ body: (URL) throws -> T) rethrows -> T? {
        guard let folder = resolve() else { return nil }
        return try Self.withAccess(to: folder) {
            guard (try? folder.checkResourceIsReachable()) == true, !Self.isInTrash(folder) else { return nil }
            return try body(folder)
        }
    }

    /// Whether `url` is in the Trash. A bookmark follows a folder there, and the folder stays reachable.
    public static func isInTrash(_ url: URL) -> Bool {
        // On iOS the system's Trash directory is the app's own, so a folder another provider moved to its Trash
        // shows only by the name of a parent folder.
        if !Set(url.pathComponents).isDisjoint(with: [".Trash", ".Trashes"]) { return true }
        return withAccess(to: url) {
            var relationship = FileManager.URLRelationship.other
            try? FileManager.default.getRelationship(&relationship, of: .trashDirectory, in: [], toItemAt: url)
            return relationship != .other
        }
    }

    /// Runs `body` inside `url`'s security scope. A no-op scope where `url` has none.
    public static func withAccess<T>(to url: URL, _ body: () throws -> T) rethrows -> T {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        return try body()
    }
}
