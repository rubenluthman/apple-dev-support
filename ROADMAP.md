# Roadmap

## Active

- Add a screenshot helper for UI tests to `AppleTestSupport`: wait until the window is drawn and stable, refuse a blank or one-color frame, and save or attach the shot, so apps stop writing their own. It is part 3 of the shared screenshot kit in the handbook's `ROADMAP.md`, which also holds the evidence; build it after the handbook's shot command (part 1), whose blank check it shares, and from the in-test shot code the apps have.

## Icebox

- A sandbox-ready `FolderBookmark` (security-scoped bookmarks on macOS), when a sandboxed Mac app needs one.
- Run `IsolatedDefaults` in a sandboxed Mac test host, when an app with one needs it.
- iOS counterparts of the AppKit helpers (a window scope for `UIWindow`), when a UIKit host app needs one.
