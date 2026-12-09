# Roadmap

## Active

- Make `ManualSleepTests` fail instead of hang, and drop its fixed sleep and unchecked helper.
  - `releases`, `matchesDuration`, `honorsCancellation` and `ignoresCancellation` end on `await task.value`. When the sleep under test never resumes, which is the fault each of them exists to catch, the test hangs instead of failing, and a test time limit can't end it, because cancelling the test does not cancel the awaited task. Wait for the task to finish with `waitUntil`, then release and cancel it before reading its value.
  - `fireWaitsForLateSleep` makes its task late with a fixed 100 ms sleep, which wastes time and, on a busy machine, can let the sleep arrive before `fire` checks and skip the path it tests. Hold the task on a gate that a main-actor task opens, which can run only once `fire` has checked and suspended.
  - The helper `Flag` is `@unchecked Sendable` with no comment saying why that is safe. Replace it with `OSAllocatedUnfairLock<Bool>`, which is `Sendable`.
- Clear the two build warnings in `AppleTestSupportAppKit`.
  - `OffscreenWindows.swift` reads the main-actor `NSWindow.isVisible` from a nonisolated function (`isManaged`), which a later Swift language mode makes an error. Isolate the check to the main actor; the swizzled `NSWindow` methods it serves already run on the main thread.
  - `OffscreenWindowsTests.swift` marks calls `try` that cannot throw; drop the `try`.

## Icebox

- A sandbox-ready `FolderBookmark` (security-scoped bookmarks on macOS), when a sandboxed Mac app needs one.
- Run `IsolatedDefaults` in a sandboxed Mac test host, when an app with one needs it.
- iOS counterparts of the AppKit helpers (a window scope for `UIWindow`), when a UIKit host app needs one.
