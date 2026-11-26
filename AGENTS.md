# apple-app-support – agent instructions

Small pieces of app code that Apple apps would otherwise copy: a debounced action with a generation counter, and a folder bookmark store. Swift 6.

## Commands

```bash
swift test                    # host-native tests, no simulator
./scripts/verify_commit.sh    # tests plus the shared commit checks; needs vale and gitleaks
scripts/install-hooks.sh      # once after cloning
```

## Hard boundaries

- **Generic pieces only.** Code here must work for any Apple app. No app-specific names, keys, folders or delays; those are parameters.
- **Name no app, person or machine** in code, docs, tests or commit messages.
- **`README.md` is for a stranger.** It says what each piece does and how to use it, with no internal history.
- **Public names are an API.** Rename or remove one only after a deprecation (`@available(*, deprecated, renamed:)`) that lasts at least one minor release.
- **Written public-ready, kept private** until the owner decides otherwise.

## Targets

- `AppleAppSupport` – Foundation only; builds for macOS and iOS.
- The minimum OS (macOS 13, iOS 16) is what `Duration` and `Task.sleep(for:)` need. Raise it only when a new piece needs a newer API.

## Rules

- Swift 6 strict concurrency; no `@unchecked Sendable` without a comment saying why it is safe.
- Tests are host-native `swift test` and use `apple-test-support`. They use an injectable sleep, never a fixed one. A test never returns early on a missing precondition.
- Run memory-heavy commands (`swift build`, `swift test`) through `heavy-run` where it exists; `verify_commit.sh` does this.
- Generic checks come from the shared commit-checks release pinned in `.commit-checks.json`. Never copy one into `verify_commit.sh`.
- Docs listed in `docs_only` need no version bump. Keep every doc a build reads out of that list.
