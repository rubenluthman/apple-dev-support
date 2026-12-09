import AppleTestSupport
import Foundation
import os
import Testing

@Suite("ManualSleep")
@MainActor
struct ManualSleepTests {
    let delay = Duration.seconds(30)

    @Test("a sleep ends only when released")
    func releases() async throws {
        let sleeper = ManualSleep()
        let ended = OSAllocatedUnfairLock(initialState: false)
        let task = Task {
            defer { ended.withLock { $0 = true } }
            try await sleeper.sleep(delay)
        }
        #expect(await waitUntil(timeout: 5) { sleeper.waiting(delay) == 1 })
        #expect(sleeper.waiting(delay) == 1)
        sleeper.release(delay)
        #expect(sleeper.waiting(delay) == 0)
        let result = try await result(of: task, ended: ended, on: sleeper)
        #expect((try? result.get()) != nil)
    }

    @Test("release ends only sleeps of that duration")
    func matchesDuration() async throws {
        let sleeper = ManualSleep()
        let other = Duration.seconds(1)
        let ended = OSAllocatedUnfairLock(initialState: false)
        let task = Task {
            defer { ended.withLock { $0 = true } }
            try await sleeper.sleep(delay)
        }
        #expect(await waitUntil(timeout: 5) { sleeper.waiting(delay) == 1 })
        sleeper.release(other)
        #expect(sleeper.waiting(delay) == 1)
        sleeper.release(delay)
        _ = try await result(of: task, ended: ended, on: sleeper)
    }

    @Test("a cancelled sleep throws and stops waiting")
    func honorsCancellation() async throws {
        let sleeper = ManualSleep()
        let ended = OSAllocatedUnfairLock(initialState: false)
        let task = Task {
            defer { ended.withLock { $0 = true } }
            try await sleeper.sleep(delay)
        }
        #expect(await waitUntil(timeout: 5) { sleeper.waiting(delay) == 1 })
        task.cancel()
        let result = try await result(of: task, ended: ended, on: sleeper) {
            #expect(sleeper.waiting(delay) == 0)
        }
        #expect(throws: CancellationError.self) { try result.get() }
    }

    @Test("a cancelled sleep keeps waiting when cancellation is off")
    func ignoresCancellation() async throws {
        let sleeper = ManualSleep(honorsCancellation: false)
        let ended = OSAllocatedUnfairLock(initialState: false)
        let task = Task {
            defer { ended.withLock { $0 = true } }
            try await sleeper.sleep(delay)
        }
        #expect(await waitUntil(timeout: 5) { sleeper.waiting(delay) == 1 })
        task.cancel()
        for _ in 0..<20 { await Task.yield() }
        #expect(sleeper.waiting(delay) == 1)
        sleeper.release(delay)
        let result = try await result(of: task, ended: ended, on: sleeper)
        #expect((try? result.get()) != nil)
    }

    @Test("a task cancelled before it sleeps throws at once")
    func cancelledBeforeSleep() async throws {
        let sleeper = ManualSleep()
        let ended = OSAllocatedUnfairLock(initialState: false)
        let task = Task {
            defer { ended.withLock { $0 = true } }
            while !Task.isCancelled { await Task.yield() }
            try await sleeper.sleep(delay)
        }
        task.cancel()
        let result = try await result(of: task, ended: ended, on: sleeper) {
            #expect(sleeper.waiting(delay) == 0)
        }
        #expect(throws: CancellationError.self) { try result.get() }
    }

    @Test("fire releases a sleep that a just-scheduled task starts")
    func fireAfterScheduledTask() async throws {
        let sleeper = ManualSleep()
        let ended = OSAllocatedUnfairLock(initialState: false)
        let task = Task { @MainActor in
            defer { ended.withLock { $0 = true } }
            try await sleeper.sleep(delay)
        }
        await sleeper.fire(delay, timeout: 5)
        let result = try await result(of: task, ended: ended, on: sleeper)
        #expect((try? result.get()) != nil)
    }

    @Test("fire waits for a sleep that a task reaches after work off the main actor")
    func fireWaitsForLateSleep() async throws {
        let sleeper = ManualSleep()
        let ended = OSAllocatedUnfairLock(initialState: false)
        let (gate, opener) = AsyncStream.makeStream(of: Void.self)
        let task = Task.detached { [delay] in
            defer { ended.withLock { $0 = true } }
            for await _ in gate {}
            try await sleeper.sleep(delay)
        }
        // `fire` checks once before it first suspends, and this task can run only after that, so the sleep is late.
        var waitingAtOpen: Int?
        Task { @MainActor in
            waitingAtOpen = sleeper.waiting(delay)
            opener.finish()
        }
        await sleeper.fire(delay, timeout: 5)
        #expect(waitingAtOpen == 0)
        let result = try await result(of: task, ended: ended, on: sleeper)
        #expect((try? result.get()) != nil)
    }

    @Test("fire records an issue when no sleep arrives")
    func fireTimesOut() async {
        let sleeper = ManualSleep()
        await withKnownIssue {
            await sleeper.fire(delay, timeout: 0.1)
        }
    }

    /// The result of a task that sleeps on `sleeper` and sets `ended` when it is done. A sleep that never resumes
    /// fails here instead of hanging the test, because cancelling a test does not cancel a task it awaits.
    private func result(
        of task: Task<Void, any Error>,
        ended: OSAllocatedUnfairLock<Bool>,
        on sleeper: ManualSleep,
        beforeRelease: () -> Void = {}
    ) async throws -> Result<Void, any Error> {
        #expect(await waitUntil(timeout: 5) { ended.withLock { $0 } })
        beforeRelease()
        // Frees a stuck sleep. One that never queued cannot be freed, so its result is never read.
        sleeper.release(delay)
        task.cancel()
        try #require(await waitUntil(timeout: 1) { ended.withLock { $0 } })
        return await task.result
    }
}
