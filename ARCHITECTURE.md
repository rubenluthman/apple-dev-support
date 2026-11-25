# Architecture

Two library targets, each with a matching test target.

- `AppleTestSupport` depends on Foundation, the Objective-C runtime and Swift Testing. It builds for macOS and iOS.
- `AppleTestSupportAppKit` depends on AppKit, Swift Testing and `AppleTestSupport`. macOS only.

## Process-wide state

`IsolatedDefaults` swaps the class method `+[NSUserDefaults standardUserDefaults]` once per process. Production code, `@AppStorage` and Swift's `UserDefaults.standard` all reach the suite through it. The suite is a file in a temporary folder, named by absolute path, so nothing lands in `~/Library/Preferences`. Install it from the test bundle's principal class, before any test runs; restoring per test misses keys the code under test writes, races with parallel tests and leaves settings changed when a run crashes.

## Window ownership

`TestWindow.make` adds each window to the current `WindowBag`, a task-local set by the `.windowScope` trait. A test closes only windows it made. Nothing sweeps `NSApp.windows` or `NSDocumentController.shared`, which belong to the host and to other tests.

## Swizzles

`SwizzleSet` records an undo closure per replacement and runs them in reverse, so stacked swizzles of one method unwind correctly.

## Tests

All tests are host-native (`swift test`) and run without a simulator.
