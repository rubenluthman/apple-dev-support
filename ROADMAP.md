# Roadmap

Open work for apple-test-support.

## Active

- read: `SwizzleSet` leaves a stale wrapper after swizzling an inherited method – swizzle a method on a superclass, then the same inherited method on a subclass, call `uninstall()`, and the subclass keeps the superclass's replacement for the rest of the process. Its doc comment says inherited methods restore cleanly (`Sources/AppleTestSupport/SwizzleSet.swift`, `ARCHITECTURE.md`).
- read: `IsolatedDefaults.install(at:)` returns silently when it cannot install – a `nil` suite or method lookup leaves `UserDefaults.standard` as the host's real settings with no error (`Sources/AppleTestSupport/IsolatedDefaults.swift`).
- `IsolatedDefaultsTests` has checks that pass while checking nothing: it reads the domain named `Bundle.main.bundleIdentifier ?? ""`, and `preferencesPlistExists()` turns a listing error into "no plist" (`Tests/AppleTestSupportTests/IsolatedDefaultsTests.swift`).
- Run `IsolatedDefaults` on an iOS simulator: README claims iOS support, and a suite named by an absolute path has never run there.
- read: `IsolatedDefaults` reads and writes `state` from different threads without a lock – `isActive` and `location` are nonisolated, `install` and `uninstall` run on the main actor. Its `nonisolated(unsafe)` declarations, and the one in `NotificationWaiter`, say nothing about why they are safe.
- read: `IsolatedDefaults.uninstall()` deletes the whole folder passed to `install(at:)`, including files it did not create.
- Tag v0.1.0: README already tells people to depend on `from: "0.1.0"`.
- Add a continuous integration workflow once the repository's CI policy for Apple packages is settled.

## Icebox

- Run `IsolatedDefaults` in a sandboxed Mac test host, when an app with one needs it.
- iOS counterparts of the AppKit helpers (a window scope for `UIWindow`), when a UIKit host app needs one.
