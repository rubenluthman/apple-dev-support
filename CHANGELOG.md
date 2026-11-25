# Changelog

All notable changes to apple-test-support are documented in this file. The format is based on Keep a Changelog, and this project adheres to Semantic Versioning.

## [Unreleased]

## [0.1.1] - 2026-11-25

- `SwizzleSet` accepts inherited methods again; the copy it adds to the subclass follows the superclass when nothing wraps it.

## [0.1.0] - 2026-11-25

- Add `AppleTestSupport` (`waitUntil`, `drainMainQueue`, `NotificationWaiter`, `SwizzleSet`, `SpeedRun`, `IsolatedDefaults`) and `AppleTestSupportAppKit` (`TestWindow`, `WindowBag`, `WindowScope`, `PixelProbe`).
- Requires macOS 14 and iOS 17, the versions Swift Testing needs.
