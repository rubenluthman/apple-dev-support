# Changelog

All notable changes to apple-test-support are documented in this file. The format is based on Keep a Changelog, and this project adheres to Semantic Versioning.

## [0.1.4] - 2026-11-26

- Add `SplitMix64`, a seeded random number generator, and `TestSeed`, which names its seed in failure messages.
- Add `shrink(_:stillFails:)`, which cuts a failing list of steps down to the ones that matter.

## [0.1.3] - 2026-11-26

- Add `OffscreenWindows` to `AppleTestSupportAppKit`: keeps every window of an app-hosted test run off all displays, with frames that read back as set.

## [0.1.2] - 2026-11-25

- Add `median` and `p95` for timing samples on any `Sequence<Double>`, both `nil` for an empty sequence.

## [0.1.1] - 2026-11-25

- `SwizzleSet` accepts inherited methods again; the copy it adds to the subclass follows the superclass when nothing wraps it.

## [0.1.0] - 2026-11-25

- Add `AppleTestSupport` (`waitUntil`, `drainMainQueue`, `NotificationWaiter`, `SwizzleSet`, `SpeedRun`, `IsolatedDefaults`) and `AppleTestSupportAppKit` (`TestWindow`, `WindowBag`, `WindowScope`, `PixelProbe`).
- Requires macOS 14 and iOS 17, the versions Swift Testing needs.
