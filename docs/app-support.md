# AppleAppSupport

App helpers for macOS and iOS. Add `AppleAppSupport` to an app target.

## DebouncedAction

Runs a main-actor action after changes stop, with an optional upper bound on how long a steady stream of changes can delay it.

```swift
let save = DebouncedAction(idleDelay: .milliseconds(500), maxWait: .seconds(5)) { generation, synchronous in
    document.save()
}

save.touch()             // a change: restart the idle timer
save.flush()             // run a pending action now (quit, switch document)
save.runImmediately()    // a change that should not wait
save.cancel()            // drop a pending action
```

Every `touch()` bumps a generation counter, so a timer that was superseded while it slept does nothing. The action receives the generation it runs for, and whether `flush()` called it. Pass `sleep:` to control time in tests; the default is `Task.sleep(for:)`. `settle()` waits for the scheduled timers.

## FolderBookmark

Keeps a user-chosen folder as a bookmark in `UserDefaults`, so it survives a move or rename.

```swift
let backup = FolderBookmark(key: "backupFolder")
try backup.save(pickedURL)          // after the user picks a folder
let url = backup.resolve()          // nil when unset or the folder is gone; a stale bookmark is refreshed
let count = try backup.withAccess { folder in try fileCount(in: folder) }   // nil when unreachable or in the Trash
backup.clear()
```

`withAccess` runs the closure inside the folder's security scope and ends the scope afterwards. Where the URL has no security scope, as in a Mac app without a sandbox, it is a plain call.

A bookmark follows its folder into the Trash, where the folder can still be written to until the Trash is emptied. `withAccess` therefore returns `nil` for it, and `FolderBookmark.isInTrash(_:)` tells that case from a missing folder, so an app can say which it is. The bookmark works again once the folder is put back.

On iOS the bookmark is a minimal bookmark. On macOS it is a regular bookmark without a security scope, which suits an app without a sandbox. A sandboxed Mac app needs a security-scoped bookmark, which this package does not create.
