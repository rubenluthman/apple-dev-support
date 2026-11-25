import Foundation

/// Polls `condition` on the main actor until it holds or `timeout` passes, and returns whether it holds.
///
/// Use it instead of a fixed sleep: it ends the moment the work lands and waits longer on a loaded machine.
/// A test that waits for something to happen should fail when this returns `false`.
@MainActor
public func waitUntil(timeout: TimeInterval = 10, _ condition: @MainActor () -> Bool) async -> Bool {
    let deadline = Date(timeIntervalSinceNow: timeout)
    while !condition(), Date() < deadline { try? await Task.sleep(nanoseconds: 5_000_000) }
    return condition()
}

/// Lets work already queued on the main queue run.
///
/// For a test that posts a notification an observer handles on the main queue and then asserts what did not
/// change: nothing is left to wait for, only to drain.
@MainActor
public func drainMainQueue() async {
    for _ in 0..<3 {
        await withCheckedContinuation { continuation in DispatchQueue.main.async { continuation.resume() } }
    }
}
