# Roadmap

## Active

- Guard the exit test in `IsolatedDefaultsTests` with `#if compiler(>=6.2)`: the tools version is 6.1 and exit tests need Swift 6.2, so `swift test` on a 6.1 toolchain fails to compile. Tests don't reach consumers, so this waits for the next opened version.

## Icebox

- A sandbox-ready `FolderBookmark` (security-scoped bookmarks on macOS), when a sandboxed Mac app needs one.
- Run `IsolatedDefaults` in a sandboxed Mac test host, when an app with one needs it.
- iOS counterparts of the AppKit helpers (a window scope for `UIWindow`), when a UIKit host app needs one.
