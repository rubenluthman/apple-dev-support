# apple-test-support – agent instructions

Test helpers for Apple apps and packages: wait for a condition, isolate `UserDefaults`, make and close test windows, undo method swizzles, count pixels, gate wall-clock assertions. Swift 6, Swift Testing.

## Commands

```bash
swift test                    # host-native tests, no simulator
./scripts/verify_commit.sh    # tests plus the shared commit checks; needs vale and gitleaks
scripts/install-hooks.sh      # once after cloning
```

## Hard boundaries

- **Generic helpers only.** Code here must be useful to any Apple app's tests. No app-specific probes, no test-host principal class, no machine setup.
- **Name no app, person or machine** in code, docs, tests or commit messages. Suite locations and environment flag names are parameters, never hard-coded.
- **`README.md` is for a stranger.** It explains the problem each helper solves and how to use it, with no internal history.
- **Public names are an API.** Rename or remove one only after a deprecation (`@available(*, deprecated, renamed:)`) that lasts at least one minor release.
- **Written public-ready, kept private** until the owner decides otherwise (`docs/adr/0001-public-ready-private-for-now.md`).

## Targets

- `AppleTestSupport` – Foundation only; builds for macOS and iOS.
- `AppleTestSupportAppKit` – AppKit; macOS only.
- The minimum OS of each platform is the oldest the code needs, so a dependent never has to raise its own. Raise it only when a new helper needs a newer API.

## Rules

- Swift 6 strict concurrency; no `@unchecked Sendable` without a comment saying why it is safe.
- Tests are host-native `swift test`. A test never returns early on a missing precondition; it fails or records an issue.
- Run memory-heavy commands (`swift build`, `swift test`) through `heavy-run` where it exists; `verify_commit.sh` does this.
- Generic checks come from the shared commit-checks release pinned in `.commit-checks.json`. Never copy one into `verify_commit.sh`.
- Docs listed in `docs_only` need no version bump. Keep every doc a build reads out of that list.
