# Roadmap

## Active

## Icebox

- Run `IsolatedDefaults` in a sandboxed Mac test host, when an app with one needs it.
- iOS counterparts of the AppKit helpers (a window scope for `UIWindow`), when a UIKit host app needs one.
- Make the repository public, once the owner says yes (ADR-0001). It then needs a continuous integration workflow, whose iOS job needs the test scheme described in `ARCHITECTURE.md`; while the repository is private, the tests run locally only.
