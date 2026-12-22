# AGENTS.md

Shared code for Apple apps and their tests. Three products: `AppleAppSupport` (a debounced action with a generation counter, a folder bookmark store), `AppleTestSupport` (wait for a condition, isolate `UserDefaults`, undo method swizzles, gate wall-clock assertions, seeded random tests) and `AppleTestSupportAppKit` (test windows, pixel counts, a capture helper that refuses blank or changing frames). Swift 6, Swift Testing. Public repository.

## Commands

- `scripts/install-hooks.sh` once after cloning; it installs the pinned betterleaks.
- `./scripts/verify_commit.sh` is the full gate (needs `vale`).
- `swift test` runs the host-native tests alone, with no simulator.

## Rules

- **Generic pieces only.** Code here must work for any Apple app or its tests. No app-specific names, keys, folders, probes or delays; those are parameters, and so are suite locations and environment flag names. No test-host principal class, no machine setup.
- **Public names are an API.** Rename or remove one only after a deprecation (`@available(*, deprecated, renamed:)`) that lasts at least one minor release.
- **Tests** use an injectable sleep, never a fixed one. A test never returns early on a missing precondition; it fails or records an issue.

## Targets

- `AppleAppSupport` – Foundation only; builds for macOS and iOS.
- `AppleTestSupport` – Foundation, the Objective-C runtime and Swift Testing; builds for macOS and iOS.
- `AppleTestSupportAppKit` – AppKit, Swift Testing and `AppleTestSupport`; macOS only.
- The minimum OS (macOS 14, iOS 17) is what Swift Testing needs, and `platforms` covers the whole package. Raise it only when a new piece needs a newer API.
