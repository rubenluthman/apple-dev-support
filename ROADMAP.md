# Roadmap

## Active

- `OffscreenWindows.swift` reads the main-actor `NSWindow.isVisible` from a nonisolated function (`isManaged`), which Swift 6 warns about and a later language mode makes an error. Isolate the check to the main actor.
- `OffscreenWindowsTests.swift` marks six calls `try` that cannot throw; drop the `try`.

## Icebox

- A sandbox-ready `FolderBookmark` (security-scoped bookmarks on macOS), when a sandboxed Mac app needs one.
- Run `IsolatedDefaults` in a sandboxed Mac test host, when an app with one needs it.
- iOS counterparts of the AppKit helpers (a window scope for `UIWindow`), when a UIKit host app needs one.
