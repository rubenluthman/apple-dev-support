# Roadmap

Open work for apple-test-support.

## Active

- read: `SwizzleSet` leaves a stale wrapper after swizzling an inherited method – swizzle a method on a superclass, then the same inherited method on a subclass, call `uninstall()`, and the subclass keeps the superclass's replacement for the rest of the process. Its doc comment says inherited methods restore cleanly (`Sources/AppleTestSupport/SwizzleSet.swift`, `ARCHITECTURE.md`).
- read: `waitUntil` and `NotificationWaiter.wait` block the main actor until the timeout when their task is cancelled – a `.timeLimit` cancels a test waiting on either, `Task.sleep` throws without suspending, and the loop spins. The deadline also uses `Date()`, not a monotonic clock (`Sources/AppleTestSupport/Waiting.swift`).
- read: `IsolatedDefaults.install(at:)` returns silently when it cannot install – a `nil` suite or method lookup leaves `UserDefaults.standard` as the host's real settings with no error (`Sources/AppleTestSupport/IsolatedDefaults.swift`).
- read: the declared minimum OS, macOS 10.15 and iOS 15, is false – both libraries import `Testing`, built for macOS 14 and iOS 17, and the SDK's lowest target is macOS 12. AGENTS.md also calls `AppleTestSupport` "Foundation only" (`Package.swift`, `README.md`, `AGENTS.md`).
- read: `PixelProbe.inkPixelCount` counts 0 for dark ink on a transparent view – its distance compares red, green and blue only, so black ink matches a clear background (`Sources/AppleTestSupportAppKit/PixelProbe.swift`).
- `IsolatedDefaultsTests` has checks that pass while checking nothing: it reads the domain named `Bundle.main.bundleIdentifier ?? ""`, and `preferencesPlistExists()` turns a listing error into "no plist" (`Tests/AppleTestSupportTests/IsolatedDefaultsTests.swift`).
- Run `IsolatedDefaults` on an iOS simulator: README claims iOS support, and a suite named by an absolute path has never run there.
- read: `IsolatedDefaults` reads and writes `state` from different threads without a lock – `isActive` and `location` are nonisolated, `install` and `uninstall` run on the main actor. Its `nonisolated(unsafe)` declarations, and the one in `NotificationWaiter`, say nothing about why they are safe.
- read: `IsolatedDefaults.uninstall()` deletes the whole folder passed to `install(at:)`, including files it did not create.
- `SpeedRun.expect` attaches an empty comment when given no message, and a failure shows `condition()` instead of the caller's expression (`Sources/AppleTestSupport/SpeedRun.swift`).
- Add tests for the `.windowScope` trait applied to a suite, `SpeedRun.expect` with the flag on, `NotificationWaiter(object:)` filtering, and `TestWindow.fitIntoScreen` clamping at the top-right edge.
- Tag v0.1.0: README already tells people to depend on `from: "0.1.0"`.
- Add a continuous integration workflow once the repository's CI policy for Apple packages is settled.

## Icebox

- Run `IsolatedDefaults` in a sandboxed Mac test host, when an app with one needs it.
- iOS counterparts of the AppKit helpers (a window scope for `UIWindow`), when a UIKit host app needs one.
