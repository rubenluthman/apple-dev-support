import AppleTestSupport
import Foundation
import Testing

@Suite("ManualSleep")
@MainActor
struct ManualSleepTests {
    let delay = Duration.seconds(30)

    @Test("a sleep ends only when released")
    func releases() async {
        let sleeper = ManualSleep()
        let task = Task { try await sleeper.sleep(delay) }
        #expect(await waitUntil(timeout: 5) { sleeper.waiting(delay) == 1 })
        #expect(sleeper.waiting(delay) == 1)
        sleeper.release(delay)
        #expect(sleeper.waiting(delay) == 0)
        #expect((try? await task.value) != nil)
    }

    @Test("release ends only sleeps of that duration")
    func matchesDuration() async {
        let sleeper = ManualSleep()
        let other = Duration.seconds(1)
        let task = Task { try await sleeper.sleep(delay) }
        #expect(await waitUntil(timeout: 5) { sleeper.waiting(delay) == 1 })
        sleeper.release(other)
        #expect(sleeper.waiting(delay) == 1)
        sleeper.release(delay)
        _ = try? await task.value
    }

    @Test("a cancelled sleep throws and stops waiting")
    func honorsCancellation() async {
        let sleeper = ManualSleep()
        let task = Task { try await sleeper.sleep(delay) }
        #expect(await waitUntil(timeout: 5) { sleeper.waiting(delay) == 1 })
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(sleeper.waiting(delay) == 0)
    }

    @Test("a cancelled sleep keeps waiting when cancellation is off")
    func ignoresCancellation() async {
        let sleeper = ManualSleep(honorsCancellation: false)
        let task = Task { try await sleeper.sleep(delay) }
        #expect(await waitUntil(timeout: 5) { sleeper.waiting(delay) == 1 })
        task.cancel()
        for _ in 0..<20 { await Task.yield() }
        #expect(sleeper.waiting(delay) == 1)
        sleeper.release(delay)
        #expect((try? await task.value) != nil)
    }

    @Test("a task cancelled before it sleeps throws at once")
    func cancelledBeforeSleep() async {
        let sleeper = ManualSleep()
        let task = Task {
            while !Task.isCancelled { await Task.yield() }
            try await sleeper.sleep(delay)
        }
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(sleeper.waiting(delay) == 0)
    }

    @Test("fire releases a sleep that a just-scheduled task starts")
    func fireAfterScheduledTask() async {
        let sleeper = ManualSleep()
        var finished = false
        let task = Task { @MainActor in
            try await sleeper.sleep(delay)
            finished = true
        }
        await sleeper.fire(delay)
        _ = try? await task.value
        #expect(finished)
    }

    @Test("fire waits for a sleep that a task reaches after work off the main actor")
    func fireWaitsForLateSleep() async {
        let sleeper = ManualSleep()
        let finished = Flag()
        let task = Task.detached {
            try await Task.sleep(for: .milliseconds(100))
            try await sleeper.sleep(Duration.seconds(30))
            finished.set()
        }
        await sleeper.fire(delay)
        #expect(await waitUntil(timeout: 5) { finished.isSet })
        task.cancel() // Ends a missed sleep, so a failing run does not hang.
        _ = try? await task.value
    }

    @Test("fire records an issue when no sleep arrives")
    func fireTimesOut() async {
        let sleeper = ManualSleep()
        await withKnownIssue {
            await sleeper.fire(delay, timeout: 0.1)
        }
    }
}

private final class Flag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false
    var isSet: Bool { lock.withLock { value } }
    func set() { lock.withLock { value = true } }
}
