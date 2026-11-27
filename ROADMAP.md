# Roadmap

## Active

- The comment on the apple-test-support dependency in `Package.swift` and the 0.1.1 entry in `CHANGELOG.md` say an app that pins another 0.1.x of apple-test-support can take this package, but the range starts at 0.1.4. First check with a scratch app whether SwiftPM resolves a dependency's test-only dependencies at all, then either lower the bound to the oldest release the tests need or correct the comment and the CHANGELOG line. markdown-engine's `Package.swift` comment makes the same claim.

## Icebox

- A sandbox-ready `FolderBookmark` (security-scoped bookmarks on macOS), when a sandboxed Mac app needs one.
- Make the repository public, once the owner says yes. It then needs a continuous integration workflow; while the repository is private, the tests run locally only.
