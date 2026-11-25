# Roadmap

Open work for apple-test-support.

## Active

- Decide how `SwizzleSet` treats inherited methods. Since v0.1.0, `replace` stops the process on one, but test probes wrap an inherited method on one subclass on purpose (a text view's `drawRect:`, a hosting view's `layout`), so such a caller can't adopt the package. One option: allow it again, and restore an inherited method's copy to the superclass's implementation after every other restore, which removes the stale wrapper in the stacked case (`Sources/AppleTestSupport/SwizzleSet.swift`).
- Add a continuous integration workflow once the repository's CI policy for Apple packages is settled. Its iOS job needs the test scheme described in `ARCHITECTURE.md`.

## Icebox

- Run `IsolatedDefaults` in a sandboxed Mac test host, when an app with one needs it.
- iOS counterparts of the AppKit helpers (a window scope for `UIWindow`), when a UIKit host app needs one.
