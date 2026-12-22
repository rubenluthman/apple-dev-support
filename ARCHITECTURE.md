# Architecture

Three library targets, each with a matching test target. `platforms` in `Package.swift` covers the whole package, so the minimum OS is macOS 14 and iOS 17 for all three: Swift Testing, which `AppleTestSupport` uses, is built for that target, and it is the oldest OS the package's own code needs.

- `AppleAppSupport` depends on Foundation only. It builds for macOS and iOS.
- `AppleTestSupport` depends on Foundation, the Objective-C runtime and Swift Testing. It builds for macOS and iOS.
- `AppleTestSupportAppKit` depends on AppKit, Swift Testing and `AppleTestSupport`. macOS only.

## App helpers

`DebouncedAction` is a main-actor idle timer with an optional maximum wait. Every `touch()` bumps a generation counter, so a timer that was superseded while it slept does nothing. Time is injectable (`sleep:`), so its tests advance a hand-driven sleeper instead of waiting. `FolderBookmark` stores a bookmark in `UserDefaults`, refreshes it when stale and runs work inside the folder's security scope.

## Process-wide state

`IsolatedDefaults` swaps the class method `+[NSUserDefaults standardUserDefaults]` once per process. Production code, `@AppStorage` and Swift's `UserDefaults.standard` all reach the suite through it. The suite is a file in a temporary folder, named by absolute path, so nothing lands in `~/Library/Preferences`. Install it from the test bundle's principal class, before any test runs; restoring per test misses keys the code under test writes, races with parallel tests and leaves settings changed when a run crashes.

## Window ownership

`TestWindow.make` adds each window to the current `WindowBag`, a task-local set by the `.windowScope` trait. A test closes only windows it made. Nothing sweeps `NSApp.windows` or `NSDocumentController.shared`, which belong to the host and to other tests.

## Off-screen windows

`OffscreenWindows` swizzles `NSWindow` through `SwizzleSet`: `order(_:relativeTo:)`, `frame`, the frame setters, `constrainFrameRect(_:to:)` and `screen`. A window is managed once it is visible or already shifted. Ordering one in shifts its physical frame left by a fixed offset (the width of all displays together plus 40,000 points), so it never reaches a display, and windows keep their size and relative positions. Sheets and child windows go through the same rule. `frame` subtracts the offset and the setters add it, so a frame a test sets reads back unchanged. The offset is added only to frames that are not physical yet (their x is not left of a threshold half an offset past the displays), which makes every setter idempotent when AppKit calls one setter from another. The constraint returns the rect it gets for a managed window. Install moves the visible windows, parents first, because a move carries children along.

## Captures

`Capture.frame` returns a frame of a view only once it is proven drawn, still and in the asked-for look. It lays the view out, waits for a display pass (the main run loop's `.beforeWaiting` point, after AppKit's and Core Animation's own work) and captures, then repeats until two captures in a row match and the frame is not blank. Each capture is one buffer of 8-bit sRGB RGBA. The background is the frame's most common color, and a pixel counts as different past 6 of 255 in any channel, so blank means the same in Light and Dark. When the timeout ends first, it throws a `CaptureFailure` that says why.

## Event pool

`EventPool` replaces `NSApplication.sendEvent(_:)` through `SwizzleSet` and wraps each call in its own autorelease pool. While an async test waits, XCTest passes events to that method with no pool around them, and AppKit autoreleases the window as it handles one, so without the pool every open window would live until the process ends. `TestWindow.make` and `OffscreenWindows` install it, once per process, and it stays in place.

## Swizzles

`SwizzleSet` records an undo closure per replacement and runs them in reverse, so stacked swizzles of one method unwind correctly.

A replacement on a class that only inherits the method adds a copy to the subclass, and the Objective-C runtime cannot remove an added method. `SwizzleSet` keeps one process-wide table of these copies (an `NSLock`-guarded static), with a count of live replacements per copy across all sets. After every `replace` and `uninstall`, each copy with no live replacement is set to its superclass's current implementation, ancestors before descendants, so an unwrapped copy behaves like inheritance. A replacement on a class that already has a copy counts as live, so a resync never overwrites it. A swizzle made outside `SwizzleSet` on the superclass doesn't reach a subclass that has a copy.

## Timing statistics

`median` and `p95` are properties on `Sequence<Double>`, next to `SpeedRun`. They return `nil` for an empty sequence, so a run that measured nothing fails at the caller's unwrap instead of passing a budget with a made-up zero. Both return a measured sample: the median of an even count is the upper middle sample, and p95 is the sample at index `Int(count * 0.95)`, capped at the last. Projects that moved off their own copies keep the same numbers as before, so recorded baselines stay comparable.

## Seeded random tests

`SplitMix64` is a `RandomNumberGenerator` whose sequence depends only on its seed, so one seed replays the same run on every platform. `TestSeed` carries the seed and an optional label. Its `comment` puts both into a failure message, and its `generator` starts a fresh `SplitMix64` at that seed. A failure in the log is then enough to replay it.

`shrink` is delta debugging over a list of steps: it drops chunks (halves, then quarters and so on), then single steps, and keeps a removal whenever the check still fails. It knows nothing about what a step is. The result is a list where no single step can go, not always the shortest. Steps that pass at the start throw `ShrinkInputDoesNotFail`, so a test can't report a shrunk failure that never failed.

## Tests

All tests are host-native (`swift test`) and run without a simulator.

The exit tests, which check that a helper stops the process, need Swift 6.2 or later and run on macOS only. To run `AppleTestSupportTests` on an iOS simulator, use a local scheme whose test action holds only that target: the package's own scheme also builds the macOS-only AppKit target and fails.
