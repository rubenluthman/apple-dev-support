# Changelog

All notable changes to apple-dev-support (called apple-app-support before 0.2.0) are documented in this file. The format is based on Keep a Changelog, and this project adheres to Semantic Versioning.

## [0.2.6] - 2026-12-22

- `FolderBookmark.withAccess` treats a folder in the Trash as unreachable, because what is written there goes when the Trash is emptied. The bookmark is kept, so the folder works again once it is put back. `FolderBookmark.isInTrash(_:)` tells that case from a missing folder.

## [0.2.5] - 2026-12-17

- Add `Capture.frame(of:rect:appearance:timeout:)` to `AppleTestSupportAppKit`: one capture for every in-test shot and pixel read, which waits for a display pass and two matching captures and refuses a blank frame in Light and Dark. Replace your own `cacheDisplay` code with it (not tests that time the draw itself).

## [0.2.4] - 2026-12-16

- Windows a test closes are now freed while an async test waits: `TestWindow.make` and `OffscreenWindows.install` give each event its own autorelease pool.

## [0.2.3] - 2026-12-10

- `OffscreenWindows` builds without a concurrency warning.

## [0.2.2] - 2026-12-08

- `ManualSleep.fire(_:)` now waits until a sleep of that duration is waiting, so a task that reaches its sleep late no longer hangs the test. It records a test failure after a `timeout` (10 seconds by default) when none arrives.

## [0.2.1] - 2026-12-08

- Requires Swift 6.2 or later (Xcode 26), the version its tests need.
- Add `ManualSleep` to `AppleTestSupport`: a sleep a test releases by hand, with `waiting(_:)`, `release(_:)` and `fire(_:)`, which yields before it releases.

## [0.2.0] - 2026-11-27

- The package is now apple-dev-support.
- The test helpers moved in from apple-test-support (its 0.1.4 release) with the same product names: `AppleTestSupport` and `AppleTestSupportAppKit`.
- The minimum OS is now macOS 14 and iOS 17 for the whole package, the versions Swift Testing needs.

## [0.1.2] - 2026-11-27

- Fix `DebouncedAction`: a maximum-wait timer from an ended burst could fire the next burst early.

## [0.1.1] - 2026-11-26

- An app that pins another 0.1.x release of apple-test-support can now take this package; it no longer needs exactly 0.1.4.

## [0.1.0] - 2026-11-26

- Add `DebouncedAction`: an idle timer with a maximum wait, a generation counter, `flush()` and an immediate run.
- Add `FolderBookmark`: a folder bookmark in `UserDefaults` that refreshes when stale and runs work inside security-scoped access.
