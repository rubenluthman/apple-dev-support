# apple-dev-support – agent instructions

Shared code for Apple apps and their tests. Three products: `AppleAppSupport` (a debounced action with a generation counter, a folder bookmark store), `AppleTestSupport` (wait for a condition, isolate `UserDefaults`, undo method swizzles, gate wall-clock assertions, seeded random tests) and `AppleTestSupportAppKit` (test windows, pixel counts). Swift 6, Swift Testing.

## Commands

```bash
swift test                    # host-native tests, no simulator
./scripts/verify_commit.sh    # tests plus the shared commit checks; needs vale and the pinned betterleaks from scripts/install-hooks.sh
scripts/install-hooks.sh      # once after cloning
```

## Hard boundaries

- **Generic pieces only.** Code here must work for any Apple app or its tests. No app-specific names, keys, folders, probes or delays; those are parameters. No test-host principal class, no machine setup.
- **Name no app, person or machine** in code, docs, tests or commit messages. Suite locations and environment flag names are parameters, never hard-coded.
- **`README.md` is for a stranger.** It says what each piece does and how to use it, with no internal history.
- **Public names are an API.** Rename or remove one only after a deprecation (`@available(*, deprecated, renamed:)`) that lasts at least one minor release.
- **Public:** everything committed is read by strangers, so it describes the package, never the machines or projects that use it.
- Releases reach consumers through the shared roll-out. A consumer's pin moves only through it, and its code stays with its own sessions. Work a consumer needs, such as a design question its app must settle, goes as an item in that app's `ROADMAP.md`: commit that file alone, after checking that no other session has uncommitted edits to it.

## Targets

- `AppleAppSupport` – Foundation only; builds for macOS and iOS.
- `AppleTestSupport` – Foundation, the Objective-C runtime and Swift Testing; builds for macOS and iOS.
- `AppleTestSupportAppKit` – AppKit, Swift Testing and `AppleTestSupport`; macOS only.
- The minimum OS (macOS 14, iOS 17) is what Swift Testing needs, and `platforms` covers the whole package. Raise it only when a new piece needs a newer API.

## Rules

- Swift 6 strict concurrency; no `@unchecked Sendable` without a comment saying why it is safe.
- Tests are host-native `swift test`. They use an injectable sleep, never a fixed one. A test never returns early on a missing precondition; it fails or records an issue.
- Run memory-heavy commands (`swift build`, `swift test`) through `heavy-run` where it exists; `verify_commit.sh` does this.
- Generic checks come from the shared commit-checks release pinned in `.commit-checks.json`. Never copy one into `verify_commit.sh`.
- Docs listed in `docs_only` need no version bump. Keep every doc a build reads out of that list.
- Code can't change under a released tag: the version guard (`release` in `.commit-checks.json`) wants the next version opened in `CHANGELOG.md` first.
