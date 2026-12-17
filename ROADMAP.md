# Roadmap

## Active for consumers

- After the next release, measure whether a consumer that runs `TestWindow.make` or `.windowScope` under `swift test`, with no app host, also leaves closed windows alive until the process exits.


## Active in the package

- Make `PixelProbe.inkPixelCount` read one pixel buffer instead of calling `colorAt` for each pixel. Measured 2026-12-17 in a debug build: a 1440×900 window at 2× (5.2 M pixels) took 13.4–13.6 s per count over 7 runs, while the capture helper's buffer read of the same window, two captures and a blank check included, took 0.45 s. A test that counts ink on a full window spends seconds where it could spend a fraction of one. Must not break: `PixelProbe`'s counts, checked against its current tests and against `Frame.inkPixelCount` on the same capture.
- Two CI jobs the macOS job leaves out: `AppleTestSupportTests` on an iOS simulator, through the test scheme `ARCHITECTURE.md` describes, and `swift test` on the oldest Xcode whose Swift matches `swift-tools-version`, since nothing else tests the declared minimum.

## Icebox

- Make the whole package work in a sandboxed Mac app: `FolderBookmark` makes and resolves security-scoped bookmarks, and `IsolatedDefaults` keeps its suite inside a sandboxed test host, proven by running the package's tests in a sandboxed host. No consumer's Mac app was sandboxed on 2026-12-10; build it when one is. Prior work: smart-byte/SecureBookmarkStore (MIT, pushed 2026-08-28) `Sources/SecureBookmarkStore/BookmarkStore.swift` lines 270–292 resolves with `.withSecurityScope`, starts access and renews a stale bookmark; mz2/bookmark-storage (MIT, pushed 2023-09-01) `Sources/BookmarkStorage/BookmarkStore.swift` lines 124–130 and 247 does the same. Both confirm the option set and the stale-refresh order `FolderBookmark` needs; neither covers `IsolatedDefaults`.
- UIKit counterparts of the AppKit test helpers (a window scope for `UIWindow`, the pixel probe and the capture helper), when a UIKit test host needs one. Prior work: the same two snapshot libraries cover the UIKit draw call (see the capture helper item); none has a window scope or a pixel probe. Their tests need an iOS simulator, while this package's tests run host-native without one, so they come with a way to run them that leaves `swift test` simulator-free.
