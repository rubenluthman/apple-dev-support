import AppleAppSupport
import AppleTestSupport
import Testing

@MainActor
private final class Recorder {
    var runs: [(generation: UInt64, synchronous: Bool)] = []
}

@MainActor
@Suite struct DebouncedActionTests {
    let idle = Duration.seconds(1)
    let longest = Duration.seconds(5)

    private func make(
        _ sleeper: ManualSleep, maxWait: Duration? = nil, into recorder: Recorder
    ) -> DebouncedAction {
        DebouncedAction(idleDelay: idle, maxWait: maxWait, sleep: sleeper.sleep) { generation, synchronous in
            recorder.runs.append((generation, synchronous))
        }
    }

    @Test func runsOnceAfterTheIdleDelay() async throws {
        let sleeper = ManualSleep()
        let recorder = Recorder()
        let action = make(sleeper, into: recorder)
        action.touch()
        #expect(await waitUntil { sleeper.waiting(idle) == 1 })
        #expect(recorder.runs.isEmpty)
        sleeper.release(idle)
        #expect(await waitUntil { recorder.runs.count == 1 })
        #expect(recorder.runs.first?.generation == 1)
        #expect(recorder.runs.first?.synchronous == false)
    }

    @Test func aSupersededTimerDoesNothing() async throws {
        // Timers that ignore cancellation still wake up; only the newest generation may run.
        let sleeper = ManualSleep(honorsCancellation: false)
        let recorder = Recorder()
        let action = make(sleeper, into: recorder)
        action.touch()
        action.touch()
        #expect(await waitUntil { sleeper.waiting(idle) == 2 })
        sleeper.release(idle)
        #expect(await waitUntil { recorder.runs.count == 1 })
        await drainMainQueue()
        await action.settle()
        #expect(recorder.runs.count == 1)
        #expect(recorder.runs.first?.generation == 2)
    }

    @Test func touchingAgainCancelsTheEarlierTimer() async throws {
        let sleeper = ManualSleep()
        let recorder = Recorder()
        let action = make(sleeper, into: recorder)
        action.touch()
        action.touch()
        action.touch()
        #expect(await waitUntil { sleeper.waiting(idle) == 1 })
        sleeper.release(idle)
        await action.settle()
        #expect(recorder.runs.count == 1)
        #expect(action.generation == 3)
    }

    @Test func maximumWaitFiresWhileTouchesContinue() async throws {
        let sleeper = ManualSleep()
        let recorder = Recorder()
        let action = make(sleeper, maxWait: longest, into: recorder)
        for _ in 0..<4 { action.touch() }
        #expect(await waitUntil { sleeper.waiting(longest) == 1 && sleeper.waiting(idle) == 1 })
        #expect(recorder.runs.isEmpty)
        sleeper.release(longest)
        #expect(await waitUntil { recorder.runs.count == 1 })
        #expect(recorder.runs.first?.generation == 4)
        // The run cancelled the idle timer: nothing more happens.
        await action.settle()
        #expect(sleeper.waiting(idle) == 0)
        #expect(recorder.runs.count == 1)
    }

    @Test func anEndedBurstsMaxWaitTimerDoesNotFireTheNextBurst() async throws {
        // The old timer's sleep returns, then the burst ends and a new one starts before the task resumes.
        let sleeper = ManualSleep(honorsCancellation: false)
        let recorder = Recorder()
        let action = make(sleeper, maxWait: longest, into: recorder)
        action.touch()
        #expect(await waitUntil { sleeper.waiting(longest) == 1 })
        sleeper.release(longest)
        action.cancel()
        action.touch()
        #expect(await waitUntil { sleeper.waiting(longest) == 1 })
        for _ in 0..<10 { await Task.yield() }
        #expect(recorder.runs.isEmpty)
    }

    @Test func flushRunsAPendingActionOnce() async throws {
        let sleeper = ManualSleep()
        let recorder = Recorder()
        let action = make(sleeper, maxWait: longest, into: recorder)
        action.touch()
        action.flush()
        #expect(recorder.runs.count == 1)
        #expect(recorder.runs.first?.synchronous == true)
        action.flush()
        #expect(recorder.runs.count == 1)
        await action.settle()
        #expect(recorder.runs.count == 1)
    }

    @Test func flushWithNothingPendingDoesNothing() {
        let recorder = Recorder()
        make(ManualSleep(), into: recorder).flush()
        #expect(recorder.runs.isEmpty)
    }

    @Test func runImmediatelyRunsAtOnceAndCancelsTimers() async throws {
        let sleeper = ManualSleep()
        let recorder = Recorder()
        let action = make(sleeper, maxWait: longest, into: recorder)
        action.touch()
        action.runImmediately()
        #expect(recorder.runs.count == 1)
        #expect(recorder.runs.first?.generation == 2)
        #expect(recorder.runs.first?.synchronous == false)
        await action.settle()
        #expect(sleeper.waiting(idle) == 0 && sleeper.waiting(longest) == 0)
        #expect(recorder.runs.count == 1)
    }

    @Test func cancelDropsAPendingAction() async throws {
        let sleeper = ManualSleep()
        let recorder = Recorder()
        let action = make(sleeper, into: recorder)
        action.touch()
        action.cancel()
        action.flush()
        await action.settle()
        #expect(recorder.runs.isEmpty)
    }

    @Test func defaultSleepRunsTheAction() async throws {
        let recorder = Recorder()
        let action = DebouncedAction(idleDelay: .milliseconds(1)) { generation, synchronous in
            recorder.runs.append((generation, synchronous))
        }
        action.touch()
        #expect(await waitUntil { recorder.runs.count == 1 })
    }
}
