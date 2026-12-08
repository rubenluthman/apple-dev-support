# Roadmap

## Active

- `ManualSleep.fire(_:)` can miss a sleep that a task has not reached yet: it yields 10 times instead of waiting for the sleep. Make it wait until a sleep of that duration is waiting, with a timeout that fails the test, then release it.
- Four `ManualSleepTests` wait for a sleep in a loop with no timeout, so a broken `sleep` hangs `swift test` instead of failing. Use `waitUntil` with a timeout.
- `AppleTestSupportAppKitTests` imports `AppleTestSupport` without listing it as a dependency, so the build fails under `--explicit-target-dependency-import-check error`. List it in `Package.swift`.
- The README's install snippet still says `from: "0.2.0"`, though `ManualSleep` needs 0.2.1 or later.

## Icebox

- A sandbox-ready `FolderBookmark` (security-scoped bookmarks on macOS), when a sandboxed Mac app needs one.
- Run `IsolatedDefaults` in a sandboxed Mac test host, when an app with one needs it.
- iOS counterparts of the AppKit helpers (a window scope for `UIWindow`), when a UIKit host app needs one.
