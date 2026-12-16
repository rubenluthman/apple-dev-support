# AppleTestSupportAppKit

Test helpers for windows and pixels on macOS. Add `AppleTestSupportAppKit` to a test target beside `AppleTestSupport`.

| Helper | Use |
| :--- | :--- |
| `TestWindow.make(…)` | The one way a test makes an `NSWindow`: kept alive on close, ignoring the mouse, with a frame inside the main screen (see `OffscreenWindows` for where it is physically). |
| `TestWindow.fitIntoScreen(_:)` | Move a window, and shrink it if it is too large, so its frame is inside the main screen's visible frame. `make` already does this. |
| `OffscreenWindows.install(showWindowsFlag:)` | Keep every window of a test host off all displays. |
| `.windowScope` | A Swift Testing trait that closes every window a test made when the test ends, even when it throws. |
| `WindowBag` | The windows one test made; `forget(_:)` removes one a test closes itself. |
| `PixelProbe.inkPixelCount(in:rect:)` | Count pixels that differ from the background, so a blank canvas is 0 in Light and Dark. |

```swift
@Suite(.windowScope) @MainActor struct EditorTests {
    @Test func opens() {
        let window = TestWindow.make()
        // …
    }
}
```

## Keeping test windows off the screen

A test bundle hosted by an app opens real windows, and they stay on the display for the whole run. Install the hook once, from the test bundle's principal class:

```swift
MainActor.assumeIsolated {
    OffscreenWindows.install(showWindowsFlag: "MYAPP_SHOW_TEST_WINDOWS")
}
```

Every window the host orders in is then moved to a fixed offset left of all displays: top-level windows, sheets, child windows and helper windows. The windows are real. They draw, render through `cacheDisplay` and keep their backing scale, so tests still pass; the window server just has nothing to show. Windows that are already on a display when you install are moved too. Set the environment variable you named to `1` to skip the install and watch the windows while debugging. Calling `install` again does nothing.

A test that sets a frame and reads it back gets the same frame. The hook keeps a logical frame (what `window.frame` and the frame setters use, as if the window were on screen) and a physical frame (what the window server holds, shifted by the offset). `OffscreenWindows.physicalFrame(of:)` returns the physical one. `TestWindow.make` still fits the logical frame inside the main screen.

Limits:
- A shifted window has no screen of its own. `window.screen` returns the main screen for it.
- `convertToScreen(_:)` and `NSEvent.mouseLocation` use physical coordinates, so they do not match the logical frame.
- A panel another process shows, such as a system dialog, is not touched.
- AppKit's frame constraint (`constrainFrameRect(_:to:)`) returns a managed window's frame unchanged, so a test of that constraint sees no effect.
- The hook swizzles `NSWindow` for the rest of the process. `OffscreenWindows.uninstall()` removes it and moves shifted windows back; a host never needs it.
- The first `TestWindow.make` call, or `OffscreenWindows.install`, swizzles `NSApplication.sendEvent(_:)` for the rest of the process to give each event its own autorelease pool. Without it, a window autoreleased while an event is handled stays alive until the process exits.
