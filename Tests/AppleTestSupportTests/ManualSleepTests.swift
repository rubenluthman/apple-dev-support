import AppleTestSupport
import Testing

@Suite("ManualSleep")
@MainActor
struct ManualSleepTests {
    let delay = Duration.seconds(30)

    @Test("a sleep ends only when released")
    func releases() async {
        let sleeper = ManualSleep()
        let task = Task { try await sleeper.sleep(delay) }
        while sleeper.waiting(delay) == 0 { await Task.yield() }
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
        while sleeper.waiting(delay) == 0 { await Task.yield() }
        sleeper.release(other)
        #expect(sleeper.waiting(delay) == 1)
        sleeper.release(delay)
        _ = try? await task.value
    }

    @Test("a cancelled sleep throws and stops waiting")
    func honorsCancellation() async {
        let sleeper = ManualSleep()
        let task = Task { try await sleeper.sleep(delay) }
        while sleeper.waiting(delay) == 0 { await Task.yield() }
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(sleeper.waiting(delay) == 0)
    }

    @Test("a cancelled sleep keeps waiting when cancellation is off")
    func ignoresCancellation() async {
        let sleeper = ManualSleep(honorsCancellation: false)
        let task = Task { try await sleeper.sleep(delay) }
        while sleeper.waiting(delay) == 0 { await Task.yield() }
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
}
