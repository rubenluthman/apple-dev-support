import Foundation

/// A sleep a test releases by hand, so no test waits on the wall clock.
public final class ManualSleep: @unchecked Sendable {
    // Guarded by `lock`.
    private let lock = NSLock()
    private var waiters: [(id: Int, duration: Duration, continuation: CheckedContinuation<Void, Error>)] = []
    private var nextID = 0
    private let honorsCancellation: Bool

    /// - Parameter honorsCancellation: When `false`, a cancelled sleep still waits for `release`, the way a
    ///   timer that was superseded after it woke would behave.
    public init(honorsCancellation: Bool = true) {
        self.honorsCancellation = honorsCancellation
    }

    /// Pass this where code takes an injectable sleep, such as `DebouncedAction`'s `sleep` parameter.
    public var sleep: @Sendable (Duration) async throws -> Void {
        { [self] duration in try await wait(duration) }
    }

    /// How many sleeps of exactly `duration` are waiting.
    public func waiting(_ duration: Duration) -> Int {
        lock.withLock { waiters.filter { $0.duration == duration }.count }
    }

    /// Ends every waiting sleep of exactly `duration`.
    public func release(_ duration: Duration) {
        let ended = lock.withLock {
            let ended = waiters.filter { $0.duration == duration }
            waiters.removeAll { $0.duration == duration }
            return ended
        }
        for waiter in ended { waiter.continuation.resume() }
    }

    /// Lets scheduled tasks start, then ends every waiting sleep of exactly `duration`. Use it when a test
    /// triggers work that begins a sleep in a new task: a plain `release` could run before that task waits.
    @MainActor
    public func fire(_ duration: Duration) async {
        for _ in 0..<10 { await Task.yield() }
        release(duration)
    }

    private func wait(_ duration: Duration) async throws {
        let id = lock.withLock { () -> Int in nextID += 1; return nextID }
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                // A task cancelled before this point already ran `onCancel` and found nothing to remove.
                let cancelledAlready = lock.withLock { () -> Bool in
                    if honorsCancellation, Task.isCancelled { return true }
                    waiters.append((id, duration, continuation))
                    return false
                }
                if cancelledAlready { continuation.resume(throwing: CancellationError()) }
            }
        } onCancel: {
            guard honorsCancellation else { return }
            let removed = lock.withLock { () -> [CheckedContinuation<Void, Error>] in
                let match = waiters.filter { $0.id == id }.map(\.continuation)
                waiters.removeAll { $0.id == id }
                return match
            }
            for continuation in removed { continuation.resume(throwing: CancellationError()) }
        }
    }
}
