# Roadmap

## Active

- Re-check these items, which a sort across projects took off this list because only an unusual input seemed to reach them. That call was made from each item's wording, which can undersell it. For each, look at the code and at how the package is used: put it back in this list if it was seen or ordinary use reaches it, and delete it if not.
  - Four `ManualSleepTests` (`releases`, `matchesDuration`, `honorsCancellation`, `ignoresCancellation`) still hang on `await task.value` when a broken sleep is never resumed: after `waitUntil` fails, cancel the task or stop with `#require`.
- `fireWaitsForLateSleep` makes its task late with a fixed 100 ms sleep, which wastes time and, on a busy machine, can let the sleep arrive before `fire` and skip the path it tests. Make the task late with a gate the test opens after `fire` starts.
- The test helper `Flag` is `@unchecked Sendable` with no comment saying why that is safe.

- `OffscreenWindows.swift` reads the main-actor `NSWindow.isVisible` from a nonisolated function (`isManaged`), which Swift 6 warns about and a later language mode makes an error. Isolate the check to the main actor.
- `OffscreenWindowsTests.swift` marks six calls `try` that cannot throw; drop the `try`.

## Icebox

- A sandbox-ready `FolderBookmark` (security-scoped bookmarks on macOS), when a sandboxed Mac app needs one.
- Run `IsolatedDefaults` in a sandboxed Mac test host, when an app with one needs it.
- iOS counterparts of the AppKit helpers (a window scope for `UIWindow`), when a UIKit host app needs one.
