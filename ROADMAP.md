# Roadmap

## Active

- Find prior work on capturing a view inside a test only once it has drawn, for the capture helper under Waiting. Search GitHub for open-source snapshot and screenshot test libraries for AppKit and UIKit, and read in their code and issues how they wait for layout and drawing and how they catch a blank frame. It answers whether the helper can follow or reuse one, and which waiting rule held up for their users. Done when each find is written into the helper's item with its license, file and line, or the item says why none fits.

## Waiting

- One capture helper in `AppleTestSupportAppKit` for every in-test shot and pixel read, so no Swift test writes a blank or too-early shot and no consumer keeps its own capture code. On 2026-12-10, five tests in three consumers called `cacheDisplay` themselves, and one of them waits six fixed run-loop turns instead of until the view has drawn. The helper waits until layout is done and two captures in a row match, fails the test on a blank or one-color frame in Light and Dark, and returns a PNG file, a test attachment or the raw bytes, for the whole view or a rect: at least what each copy does, built from those copies. It goes in the AppKit target, not `AppleTestSupport`, which builds for iOS and can't import AppKit. Must not break: `PixelProbe`'s counts, and `swift test` running host-native without a simulator. `PixelProbe` reads each pixel through `colorAt`, so time its check on a full-window shot before the helper runs it on every capture (not measured). Done when this package's tests show the helper waits for a view that draws late, refuses a blank view in both appearances and returns a stable view on the first match, and the release notes tell each of the three consumers to replace its copy. Waits for part 1 of the shared screenshot kit in the handbook's `ROADMAP.md`, the handbook's shot command, whose blank rule this helper uses; that item holds the evidence and the order of the parts, and the session that lands part 1 moves this item to Active.

## Icebox

- Make the whole package work in a sandboxed Mac app: `FolderBookmark` makes and resolves security-scoped bookmarks, and `IsolatedDefaults` keeps its suite inside a sandboxed test host, proven by running the package's tests in a sandboxed host. No consumer's Mac app was sandboxed on 2026-12-10; build it when one is.
- UIKit counterparts of the AppKit test helpers (a window scope for `UIWindow`, the pixel probe and the capture helper), when a UIKit test host needs one. Their tests need an iOS simulator, while this package's tests run host-native without one, so they come with a way to run them that leaves `swift test` simulator-free.
