# Changelog

All notable changes to apple-app-support are documented in this file. The format is based on Keep a Changelog, and this project adheres to Semantic Versioning.

## [0.2.0] - Unreleased

## [0.1.2] - 2026-11-27

- Fix `DebouncedAction`: a maximum-wait timer from an ended burst could fire the next burst early.

## [0.1.1] - 2026-11-26

- An app that pins another 0.1.x release of apple-test-support can now take this package; it no longer needs exactly 0.1.4.

## [0.1.0] - 2026-11-26

- Add `DebouncedAction`: an idle timer with a maximum wait, a generation counter, `flush()` and an immediate run.
- Add `FolderBookmark`: a folder bookmark in `UserDefaults` that refreshes when stale and runs work inside security-scoped access.
