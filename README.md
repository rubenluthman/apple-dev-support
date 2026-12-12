# apple-dev-support

Swift helpers for Apple apps and their tests. These pieces otherwise get copied from project to project, and the copies drift apart. Here they are written once, tested once and versioned, so every project gets each fix.

Most of the package is about tests that run inside a real app: tests that must not touch the user's settings or screen, must not wait on the clock, and must fail the same way twice.

## What's in it

| Library | Platforms | What it gives |
| :--- | :--- | :--- |
| `AppleAppSupport` | macOS, iOS | App helpers: an action that runs once changes stop, and a store for a folder the user picked. |
| `AppleTestSupport` | macOS, iOS | Test helpers for waiting, settings, timing, swizzling and random tests that can be replayed. |
| `AppleTestSupportAppKit` | macOS | Test helpers for windows and pixels. |

## Problems the test helpers solve

| Problem | Helper |
| :--- | :--- |
| A test bundle hosted by an app writes the app's real `UserDefaults`, so running the tests changes the settings of whoever runs them. | `IsolatedDefaults` |
| An app-hosted run puts its windows on the display for minutes, so the Mac can't be used while tests run. | `OffscreenWindows` |
| Tests leave windows open, or close windows another test owns. | `TestWindow`, `.windowScope`, `WindowBag` |
| A fixed `sleep` is too short on a busy machine and wastes time on a quiet one. | `waitUntil`, `NotificationWaiter`, `ManualSleep` |
| A speed assertion fails a commit because the machine was busy. | `SpeedRun` |
| A method swizzle left in place changes every later test. | `SwizzleSet` |
| A pixel test that counts "not white" calls a blank dark canvas all ink. | `PixelProbe` |
| A random test fails with a seed nobody can find in the log, or with hundreds of steps when three would show the bug. | `TestSeed`, `SplitMix64`, `shrink` |

## Requirements

Swift 6.2 or later (Xcode 26 or later), macOS 14 or iOS 17. The whole package needs those versions because Swift Testing does.

## Install

```swift
.package(url: "https://github.com/rubenluthman/apple-dev-support", from: "0.2.3")
```

Add `AppleAppSupport` to an app target. Add `AppleTestSupport` to a test target, and `AppleTestSupportAppKit` as well when the tests make windows or read pixels.

## AppleAppSupport

### DebouncedAction

Runs a main-actor action after changes stop, with an optional upper bound on how long a steady stream of changes can delay it.

```swift
let save = DebouncedAction(idleDelay: .milliseconds(500), maxWait: .seconds(5)) { generation, synchronous in
    document.save()
}

save.touch()             // a change: restart the idle timer
save.flush()             // run a pending action now (quit, switch document)
save.runImmediately()    // a change that should not wait
save.cancel()            // drop a pending action
```

Every `touch()` bumps a generation counter, so a timer that was superseded while it slept does nothing. The action receives the generation it runs for, and whether `flush()` called it. Pass `sleep:` to control time in tests; the default is `Task.sleep(for:)`. `settle()` waits for the scheduled timers.

### FolderBookmark

Keeps a user-chosen folder as a bookmark in `UserDefaults`, so it survives a move or rename.

```swift
let backup = FolderBookmark(key: "backupFolder")
try backup.save(pickedURL)          // after the user picks a folder
let url = backup.resolve()          // nil when unset or the folder is gone; a stale bookmark is refreshed
let count = backup.withAccess { folder in try fileCount(in: folder) }   // nil when unreachable
backup.clear()
```

`withAccess` runs the closure inside the folder's security scope and ends the scope afterwards. Where the URL has no security scope, as in a Mac app without a sandbox, it is a plain call.

On iOS the bookmark is a minimal bookmark. On macOS it is a regular bookmark without a security scope, which suits an app without a sandbox. A sandboxed Mac app needs a security-scoped bookmark, which this package does not create.

## AppleTestSupport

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

### Random tests that can be replayed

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

## AppleTestSupportAppKit

| Helper | Use |
| :--- | :--- |
| `TestWindow.make(…)` | The one way a test makes an `NSWindow`: kept alive on close, ignoring the mouse, with a frame inside the main screen (see `OffscreenWindows` for where it is physically). |
| `TestWindow.fitIntoScreen(_:)` | Move a window, and shrink it if it is too large, so its frame is inside the main screen's visible frame. `make` already does this. |
| `OffscreenWindows.install(showWindowsFlag:)` | Keep every window of a test host off all displays. |
| `.windowScope` | A Swift Testing trait that closes every window a test made when the test ends, even when it throws. |
| `WindowBag` | The windows one test made; `forget(_:)` removes one a test closes itself. |
| `PixelProbe.inkPixelCount(in:rect:)` | Count pixels that differ from the background, so a blank canvas is 0 in Light and Dark. |

```swift
@Suite(.windowScope) @MainActor struct EditorTests {
    @Test func opens() {
        let window = TestWindow.make()
        // …
    }
}
```

### Keeping test windows off the screen

A test bundle hosted by an app opens real windows, and they stay on the display for the whole run. Install the hook once, from the test bundle's principal class:

```swift
MainActor.assumeIsolated {
    OffscreenWindows.install(showWindowsFlag: "MYAPP_SHOW_TEST_WINDOWS")
}
```

Every window the host orders in is then moved to a fixed offset left of all displays: top-level windows, sheets, child windows and helper windows. The windows are real. They draw, render through `cacheDisplay` and keep their backing scale, so tests still pass; the window server just has nothing to show. Windows that are already on a display when you install are moved too. Set the environment variable you named to `1` to skip the install and watch the windows while debugging. Calling `install` again does nothing.

A test that sets a frame and reads it back gets the same frame. The hook keeps a logical frame (what `window.frame` and the frame setters use, as if the window were on screen) and a physical frame (what the window server holds, shifted by the offset). `OffscreenWindows.physicalFrame(of:)` returns the physical one. `TestWindow.make` still fits the logical frame inside the main screen.

Limits:
- A shifted window has no screen of its own. `window.screen` returns the main screen for it.
- `convertToScreen(_:)` and `NSEvent.mouseLocation` use physical coordinates, so they do not match the logical frame.
- A panel another process shows, such as a system dialog, is not touched.
- AppKit's frame constraint (`constrainFrameRect(_:to:)`) returns a managed window's frame unchanged, so a test of that constraint sees no effect.
- The hook swizzles `NSWindow` for the rest of the process. `OffscreenWindows.uninstall()` removes it and moves shifted windows back; a host never needs it.

## License

MIT.
