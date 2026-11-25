import Foundation

/// Counts posts of one notification name from creation on, so a test can wait for the post it triggered.
///
/// An observer closure must capture something `Sendable` under Swift 6; this class holds the count so a test
/// does not need its own counter.
@MainActor
public final class NotificationWaiter {
    /// How many posts arrived since creation.
    public private(set) var count = 0
    // Safe: written once in `init`, read only in `deinit`, after every other use has ended.
    nonisolated(unsafe) private var observer: NSObjectProtocol?

    public init(_ name: Notification.Name, object: AnyObject? = nil) {
        observer = NotificationCenter.default.addObserver(forName: name, object: object, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.count += 1 }
        }
    }

    deinit { if let observer { NotificationCenter.default.removeObserver(observer) } }

    /// True once at least `posts` posts arrived, after a final drain so observers queued behind it have run.
    public func wait(posts: Int = 1, timeout: TimeInterval = 10) async -> Bool {
        let arrived = await waitUntil(timeout: timeout) { count >= posts }
        await drainMainQueue()
        return arrived
    }
}
