import Foundation

/// Debounces a main-actor action with an idle timer and an optional maximum wait.
///
/// Every `touch()` bumps a monotonic generation, so a timer that was superseded while it slept
/// does nothing. `flush()` runs a pending action synchronously (stop, switch, quit).
@MainActor
public final class DebouncedAction {
    /// Waits for a duration. Throws when the waiting task is cancelled.
    public typealias Sleep = @Sendable (Duration) async throws -> Void

    /// The default sleep: `Task.sleep(for:)`.
    public static let systemSleep: Sleep = { try await Task.sleep(for: $0) }

    public private(set) var generation: UInt64 = 0
    private var dirty = false
    private var idleTask: Task<Void, Never>?
    private var maxWaitTask: Task<Void, Never>?
    private var burst: UInt64 = 0
    private let idleDelay: Duration
    private let maxWait: Duration?
    private let sleep: Sleep
    private let perform: @MainActor (_ generation: UInt64, _ synchronous: Bool) -> Void

    /// - Parameters:
    ///   - idleDelay: How long after the last `touch()` the action runs.
    ///   - maxWait: Runs the action this long after the first `touch()` of a burst, even while touches continue.
    ///   - sleep: Replace to control time in tests.
    ///   - perform: Receives the generation it runs for, and whether `flush()` called it.
    public init(
        idleDelay: Duration,
        maxWait: Duration? = nil,
        sleep: @escaping Sleep = DebouncedAction.systemSleep,
        perform: @escaping @MainActor (_ generation: UInt64, _ synchronous: Bool) -> Void
    ) {
        self.idleDelay = idleDelay
        self.maxWait = maxWait
        self.sleep = sleep
        self.perform = perform
    }

    /// Records a change and restarts the idle timer.
    public func touch() {
        generation &+= 1
        dirty = true
        let current = generation
        let sleep = self.sleep
        let idleDelay = self.idleDelay
        idleTask?.cancel()
        idleTask = Task { @MainActor [weak self] in
            do { try await sleep(idleDelay) } catch { return }
            guard let self, self.generation == current else { return }
            self.fire(synchronous: false)
        }
        if let maxWait, maxWaitTask == nil {
            burst &+= 1
            let currentBurst = burst
            maxWaitTask = Task { @MainActor [weak self] in
                do { try await sleep(maxWait) } catch { return }
                // The sleep can return just before cancel(), flush() or runImmediately() ends this burst; a
                // new burst must not be fired early by the old timer.
                guard let self, self.burst == currentBurst, self.maxWaitTask != nil else { return }
                self.fire(synchronous: false)
            }
        }
    }

    /// Records a change and runs the action now, without waiting for the idle delay.
    /// Pending timers are cancelled. `perform` gets `synchronous == false`.
    public func runImmediately() {
        generation &+= 1
        dirty = true
        fire(synchronous: false)
    }

    /// Runs a pending action now. Does nothing when nothing is pending.
    public func flush() {
        fire(synchronous: true)
    }

    /// Cancels a pending action without running it.
    public func cancel() {
        dirty = false
        idleTask?.cancel()
        idleTask = nil
        maxWaitTask?.cancel()
        maxWaitTask = nil
    }

    /// Test hook: waits for the timer tasks that are currently scheduled.
    public func settle() async {
        let idle = idleTask
        let maxWait = maxWaitTask
        await idle?.value
        await maxWait?.value
    }

    private func fire(synchronous: Bool) {
        idleTask?.cancel()
        idleTask = nil
        maxWaitTask?.cancel()
        maxWaitTask = nil
        guard dirty else { return }
        dirty = false
        perform(generation, synchronous)
    }
}
