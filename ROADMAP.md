# Roadmap

Open work for apple-app-support.

## Active

- `Package.swift:11-12` and the 0.1.1 CHANGELOG entry say an app that pins another 0.1.x of apple-test-support can take this package, but the range starts at 0.1.4. First check with a scratch app whether SwiftPM resolves a dependency's test-only dependencies at all, then either lower the bound to the oldest release the tests need or correct the comment and the CHANGELOG line. markdown-engine's `Package.swift` comment makes the same claim.
- Add a continuous integration workflow once the repository's CI policy for Apple packages is settled.

## Icebox

- A sandbox-ready `FolderBookmark` (security-scoped bookmarks on macOS), when a sandboxed Mac app needs one.
