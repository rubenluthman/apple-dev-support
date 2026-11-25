# Roadmap

Open work for apple-test-support.

## Active

- Tag v0.1.0: README already tells people to depend on `from: "0.1.0"`.
- Add a continuous integration workflow once the repository's CI policy for Apple packages is settled. Its iOS job needs the test scheme described in `ARCHITECTURE.md`.

## Icebox

- Run `IsolatedDefaults` in a sandboxed Mac test host, when an app with one needs it.
- iOS counterparts of the AppKit helpers (a window scope for `UIWindow`), when a UIKit host app needs one.
