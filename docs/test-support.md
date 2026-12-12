# AppleTestSupport

Test helpers for macOS and iOS. Add `AppleTestSupport` to a test target.

| Helper | Use |
| :--- | :--- |
| `waitUntil(timeout:_:)` | Poll a condition on the main actor until it holds or the timeout passes. |
| `drainMainQueue()` | Let work already queued on the main queue run, before asserting that something did not change. |
| `NotificationWaiter` | Count posts of one notification and wait for the post a test triggered. |
| `ManualSleep` | A sleep a test releases by hand, so it never waits on the clock. Pass `sleep` where code takes an injectable sleep; `waiting(_:)` counts the waiters, `release(_:)` ends them, and `fire(_:timeout:)` waits until a sleep of that duration is waiting, then ends it, and records a test failure if none arrives within the timeout (10 seconds by default). |
| `SwizzleSet` | Replace instance-method implementations and restore them in reverse order. |
| `SpeedRun` | `SpeedRun(flag:).expect` checks a condition only when the environment variable you name is `1`. `samples.median` and `samples.p95` summarize timing samples, and are `nil` for an empty list. |
| `IsolatedDefaults` | Point `UserDefaults.standard` at a throwaway suite for the whole process. |
| `SplitMix64` | A seeded random number generator: one seed gives the same sequence on every platform. |
| `TestSeed` | A seed with an optional label; `seed.comment` puts `seed 42 (editing)` in a failure message, and `seed.generator` replays it. |
| `shrink(_:stillFails:)` | Cut a failing list of steps down to one where removing any single step makes the failure go away. |

```swift
// Once, in the test bundle's principal class:
MainActor.assumeIsolated { IsolatedDefaults.install() }

// In a test:
#expect(await waitUntil { model.isReady })
```

`IsolatedDefaults.install()` names the suite by an absolute path in a temporary folder. A suite named like a bundle identifier leaves a plist in `~/Library/Preferences` that `removePersistentDomain` does not remove.

## Random tests that can be replayed

```swift
@Test(arguments: [1, 2, 3] as [UInt64])
func editsKeepTheInvariant(_ value: UInt64) throws {
    let seed = TestSeed(value, label: "editing")
    var rng = seed.generator
    let steps = (0..<300).map { _ in Step.random(using: &rng) }
    if failure(after: steps) {
        let minimal = try shrink(steps) { failure(after: $0) }
        Issue.record("\(seed): fails after \(minimal)")
    }
}
```

`shrink` drops chunks of steps, then single steps, and keeps their order. The result is a list where no single step can go, not always the shortest list. It throws `ShrinkInputDoesNotFail` when the steps it is given pass.
