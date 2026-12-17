# apple-dev-support

Swift helpers for Apple apps and their tests. These pieces otherwise get copied from project to project, and the copies drift apart. Here they are written once, tested once and versioned, so every project gets each fix.

Most of the package is about tests that run inside a real app: tests that must not touch the user's settings or screen, must not wait on the clock, and must fail the same way twice.

## What's in it

| Library | Platforms | What it gives |
| :--- | :--- | :--- |
| [`AppleAppSupport`](docs/app-support.md) | macOS, iOS | App helpers: an action that runs once changes stop, and a store for a folder the user picked. |
| [`AppleTestSupport`](docs/test-support.md) | macOS, iOS | Test helpers for waiting, settings, timing, swizzling and random tests that can be replayed. |
| [`AppleTestSupportAppKit`](docs/test-support-appkit.md) | macOS | Test helpers for windows and pixels. |

## Problems the test helpers solve

| Problem | Helper |
| :--- | :--- |
| A test bundle hosted by an app writes the app's real `UserDefaults`, so running the tests changes the settings of whoever runs them. | `IsolatedDefaults` ([docs](docs/test-support.md)) |
| An app-hosted run puts its windows on the display for minutes, so the Mac can't be used while tests run. | `OffscreenWindows` ([docs](docs/test-support-appkit.md)) |
| Tests leave windows open, or close windows another test owns. | `TestWindow`, `.windowScope`, `WindowBag` ([docs](docs/test-support-appkit.md)) |
| A fixed `sleep` is too short on a busy machine and wastes time on a quiet one. | `waitUntil`, `NotificationWaiter`, `ManualSleep` ([docs](docs/test-support.md)) |
| A speed assertion fails a commit because the machine was busy. | `SpeedRun` ([docs](docs/test-support.md)) |
| A method swizzle left in place changes every later test. | `SwizzleSet` ([docs](docs/test-support.md)) |
| A pixel test that counts "not white" calls a blank dark canvas all ink. | `PixelProbe` ([docs](docs/test-support-appkit.md)) |
| A test shoots a view before it has drawn and saves or compares a blank image. | `Capture` ([docs](docs/test-support-appkit.md)) |
| A random test fails with a seed nobody can find in the log, or with hundreds of steps when three would show the bug. | `TestSeed`, `SplitMix64`, `shrink` ([docs](docs/test-support.md)) |

## Requirements

Swift 6.2 or later (Xcode 26 or later), macOS 14 or iOS 17. The whole package needs those versions because Swift Testing does.

## Install

```swift
.package(url: "https://github.com/rubenluthman/apple-dev-support", from: "0.2.4")
```

Add `AppleAppSupport` to an app target. Add `AppleTestSupport` to a test target, and `AppleTestSupportAppKit` as well when the tests make windows or read pixels.

## Quick start

Keep a test bundle hosted by an app away from the real settings, then wait for a condition instead of sleeping:

```swift
// Once, in the test bundle's principal class:
MainActor.assumeIsolated { IsolatedDefaults.install() }

// In a test:
#expect(await waitUntil { model.isReady })
```

Each library's helpers, with examples and limits: [AppleAppSupport](docs/app-support.md), [AppleTestSupport](docs/test-support.md), [AppleTestSupportAppKit](docs/test-support-appkit.md).

## License

MIT.
